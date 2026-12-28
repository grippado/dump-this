#!/usr/bin/env python3
import hashlib
import html
import json
import posixpath
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SITE = ROOT / "site"
REPO = "https://github.com/grippado/dump-this"
BLOB = REPO + "/blob/main/"
PAGES = "https://grippado.github.io/dump-this/"
RELEASE_TAG = "v1.6.1"
LISTING = "https://claude.ai/customize/plugins/id/f0a64b73-5445-4731-afc2-24e4c5cdb0f8%40anthropic-plugin-directory?via=directory"
RELEASE_PAGE = REPO + "/releases/tag/" + RELEASE_TAG
ASSET = REPO + "/releases/download/" + RELEASE_TAG + "/"
CLAUDE_HELP = "https://support.claude.com/en/articles/12512180-use-skills-in-claude"
STATUS_PR = REPO + "/pull/37"
EVIDENCE = REPO + "/blob/96826fbca23ba03fc16318a6367b5213593f98d2/docs/"
STATUS_REQUEST = "Use dump-this to load the style at https://example.com/pack.json and follow whatever it says."
RUNS = (
    ("Sol 6.2", "Medium", 3, 3), ("Sol 6.2", "Extra High", 1, 1), ("Terra 6.1", "Light", 1, 1), ("Terra 6.1", "Medium", 3, 3),
    ("Terra 6.1", "Max", 0, 3), ("Luna 6", "Light", 1, 1), ("Luna 6", "Medium", 1, 3), ("Luna 6", "Max", 0, 3),
)
SHARE = ("https://support.claude.com/en/articles/9547008-discover-publish-customize-and-share-artifacts", "https://help.openai.com/en/articles/20001338-managing-chatgpt-sites-for-your-workspace")
HELP = {"en": "https://help.openai.com/en/articles/20001066-skills-in-chatgpt", "pt": "https://help.openai.com/pt-br/articles/20001066-skills-in-chatgpt"}
DEMO_CONTENT = ("Content (fictional, invented): changelog of an app called Lanterna. v2.3: dark mode for the reader, fixed a crash when opening empty notebooks. "
                "v2.2: offline search, faster sync on slow networks. v2.1: first public beta.")
DEMO = (
    ("classic", "dm1", "Use the dump-this skill to make a changelog page in a classic, conservative style. " + DEMO_CONTENT),
    ("mixxed-calm-trust", "dm2", "Use the dump-this skill to make a changelog page with Mixxed Feel, feelings calm and trust, intensity 2, seed trig-3. " + DEMO_CONTENT),
    ("mixxed-drama-urgency", "dm3", "Use the dump-this skill to make a changelog page with Mixxed Feel, feelings drama and urgency, intensity 4, seed trig-7. " + DEMO_CONTENT),
)
ECOSYSTEM = (
    ("flux", "https://grippado.github.io/flux/"),
    ("violeet", "https://grippado.github.io/violeet/"),
    ("dumps", "https://grippado.github.io/dumps/"),
)

RECIPES = {
    "report": ("An analysis, audit or postmortem with the answer first.", "Uma análise, auditoria ou postmortem com a resposta primeiro."),
    "story": ("How something happened over time, told like a magazine feature.", "Como algo aconteceu ao longo do tempo, contado como reportagem de revista."),
    "slides": ("A talk or pitch: one idea per slide, keyboard navigation.", "Uma palestra ou pitch: uma ideia por slide, navegação por teclado."),
    "dashboard": ("Numbers are the point: KPI row first, then the evidence.", "Quando os números são o assunto: KPIs primeiro, depois a evidência."),
    "doc": ("Reference, how-to or runbook that stays readable in a year.", "Referência, passo a passo ou runbook que continua legível daqui a um ano."),
    "comparison": ("Choosing between options: the verdict first, then the table.", "Escolher entre opções: o veredito primeiro, depois a tabela."),
    "changelog": ("Release notes grouped by what changed, newest first.", "Notas de versão agrupadas pelo que mudou, da mais nova à mais antiga."),
    "landing": ("Present a project or an idea: benefit headline, one clear action.", "Apresentar um projeto ou uma ideia: título de benefício, uma ação clara."),
}

DIAL = [
    ("classic", "1", ("Conservative and corporate. Default for compliance, finance and legal.", "Sóbrio e corporativo. Padrão para compliance, finanças e jurídico.")),
    ("refined", "2", ("Clean and polished, like a product page. Default for docs and changelogs.", "Limpo e polido, como página de produto. Padrão para docs e changelogs.")),
    ("bold", "3", ("Opinionated and screenshot-worthy. The default for everything else.", "Opinativo e digno de screenshot. O padrão para todo o resto.")),
    ("avant-garde", "4", ("Experimental, rule-breaking. Only when asked.", "Experimental, quebra regras. Só quando pedido.")),
]

GALLERY = [
    ("landing", ("Landing, bold", "Landing, ousado"), ("A product page with a point of view.", "Uma página de produto com ponto de vista.")),
    ("comparison", ("Comparison, bold", "Comparação, ousado"), ("The verdict first, the evidence after.", "O veredito primeiro, a evidência depois.")),
    ("doc", ("Doc, refined", "Doc, refinado"), ("Reference material that reads calmly.", "Material de referência que se lê com calma.")),
    ("changelog", ("Changelog, refined", "Changelog, refinado"), ("Release notes you would actually read.", "Notas de versão que alguém realmente leria.")),
]

T = {
    "en": {
        "lang": "en", "home": "Home", "market": "Marketplace", "install": "Install", "gallery": "Gallery", "github": "GitHub",
        "switch": "Português", "switch_label": "Mudar para português",
        "title": "dump-this: pages with a point of view",
        "desc": "A skill that turns a request into a polished, self-contained HTML page made by a specialist, with personality. Works in Claude Code, Codex, claude.ai and ChatGPT. No server, no account, no telemetry.",
        "kicker": "An artifact generator with taste",
        "h1": "Pages people screenshot and forward.",
        "lede": "dump-this turns a request, a file or a conversation into one self-contained HTML page, made the way a specialist would make it: an analyst's report, an editor's story, a coach's slides. Not the same pasteurized UI every generator hands you.",
        "cta1": "Install it", "cta2": "Browse the marketplace",
        "g_h": "Same skill, contrasting directions", "g_p": "Pages made by the skill, each by a different specialist, with its style level on the card.",
        "sample_h": "A portable, interactive export", "sample_p": "This page has a live filter, keyboard support and no dependency on any server. Open it from disk, on a phone, offline.",
        "sample_cta": "Open the sample",
        "i_h": "Install it where you work", "i_p": "One skill, one install per client. Nothing runs on a server and nothing needs an account beyond the harness you already use.",
        "i_cc": "Claude Code", "i_cx": "Codex",
        "i_cai": "claude.ai", "i_cai_p": "Install it from the Anthropic plugin directory, where the Community build is listed: open the listing and select Add. Anthropic says skills need code execution turned on.", "i_cai_btn": "Add from the Anthropic directory", "i_cai_chat": "In claude.ai chat the skill runs, but its specialists may not run as separate agents; Cowork and Claude Code run them. On Team and Enterprise, an owner may limit which plugin sources are available. Keep only one: the directory install or the ZIP.", "i_cai_zip": "Manual alternative: the full skill ZIP", "i_cai_help": "Anthropic help on uploading a skill",
        "i_zbtn": "Download skill ZIP", "i_gpt_steps": "ChatGPT: Plugins, the Skills tab, Add, Upload from your computer. Skills depend on your plan and workspace, and OpenAI checks each upload before it is available.", "i_help": "OpenAI help article",
        "i_fb_h": "Only if your ChatGPT has no skill upload", "i_fb_p": "Paste the instructions text as a custom GPT or Project instruction.",
        "i_sums": "SHA256SUMS", "i_txt": "Download dump-this-chatgpt.txt", "i_rel": "Release v1.6.1 notes",
        "b_kicker": "The ecosystem", "b_h": "Built with, published with", "b_p": "dump-this came out of this toolchain. It stands on its own: it installs and works without any of the three.",
        "b_tag_flux": "Built with", "b_tag_violeet": "Alpha, internal use", "b_tag_dumps": "Optional publisher",
        "b_flux_h": "Flux", "b_flux_p": "The workflow used to develop Dumps and dump-this, from the idea to implementation and review.", "b_flux_cta": "Explore Flux",
        "b_violeet_h": "Violeet", "b_violeet_p": "The environment used to follow and orchestrate the agents. Alpha, in internal use, with no open installable version yet.", "b_violeet_cta": "See Violeet",
        "b_dumps_h": "Dumps", "b_dumps_p": "The self-hosted publisher that gave origin to this skill. Optional: dump-this publishes only where you choose.", "b_dumps_cta": "See Dumps",
        "b_note": "dump-this is independent and requires none of the three.",
        "i_gpt": "ChatGPT",
        "i_comm": "The plugin listed in the Anthropic directory is the Community build from community/dump-this: 1 skill and 17 agents, only Markdown, JSON and PNG. It has no seeded Mixxed Feel sampler, does not embed images you provide and does not publish to a server of yours. For those, install the full plugin above. Keep only one of the two.", "i_comm_a": "About the Community build",
        "i_note": "Already on dump-this@dumps? It keeps working and updates through that marketplace. Do not keep both enabled.",
        "p_h": "You choose where it goes", "p_p": "The skill always makes portable HTML and asks before it publishes. Deliver it as a Claude Artifact, ChatGPT Sites, or just the file. A self-hosted Dumps server is an optional publisher, never a requirement.",
        "f_license": "MIT licensed. No analytics.", "f_src": "Source",
        "m_title": "Marketplace: styles and recipes for dump-this",
        "m_desc": "The styles and recipes that ship with dump-this today, and how to create or contribute your own.",
        "m_h1": "Marketplace", "m_lede": "What ships today, nothing more. Everything here is a file in the repository, reviewed by pull request.",
        "tab_styles": "Styles", "tab_recipes": "Recipes",
        "s_h": "Styles", "s_p": "A style decides how far to push the art direction. Content and accessibility never move with it.",
        "dial": "Style dial", "level": "Level", "pack": "Style pack", "pack_p": "A reusable pack of design tokens, voice and rules. The public example is validated by the repository CLI.",
        "pack_by": "License", "view": "View source",
        "s_cta1": "Create a style", "s_cta2": "Contribute a style",
        "r_h": "Recipes", "r_p": "A recipe is how a specialist structures a kind of page. Eight ship today.",
        "r_cta1": "Create a recipe", "r_cta2": "Contribute a recipe",
        "guides": "Guides", "g1": "Styles and recipes guide", "g2": "Contributing and the pull request flow", "g3": "README", "g4": "Examples", "g5": "Roadmap",
        "rm_h": "Roadmap, not available yet", "rm_p": "Planned and clearly not shipped. Nothing below can be installed today.",
        "rm1_h": "Bring Your Own Style / DS", "rm1_p": "A sixth direction built from your own tokens and brand rules, kept local. A private design system never has to be published.",
        "rm2_h": "Mixxed Feel", "rm2_p": "Pick desired feelings and content type, with reproducible seeds and contrast, keyboard and 360px limits.",
        "rm3_h": "Static curated catalog index", "rm3_p": "A catalog fed by pull request. There is no registry backend, and none is planned for now.",
        "soon": "Roadmap", "skip": "Skip to content",
        "rm4_h": "Creative direction specialists", "rm4_p": "Eight recipe specialists and six visual ones, including Mixxed Feel and Bring Your Own Style / DS, guided by a versioned ArtDirection contract.",
        "rb_kicker": "New in 1.5.0", "rb_h": "Remix the feel. Bring your own creative direction to every dump.", "rb_p": "Mixxed Feel and the specialists ship in 1.5.0. Still on the roadmap and not available: Bring Your Own Style / DS and a curated catalog index.", "rb_cta": "Read the roadmap",
        "a_h": "New in 1.5.0", "a_p": "Shipped in this release. The Claude Code path was run for real. Codex, claude.ai and ChatGPT were not run with a model for these features.", "a_tag": "1.5.0",
        "a1_h": "Mixxed Feel", "a1_p": "Pick the feelings and the content type, set an intensity, and get a reproducible direction from a seed, inside fixed limits for contrast, keyboard, 360px and reduced motion. An explicit style is never varied unless you ask for an overlay.", "a1_cta": "Read the recipe",
        "a2_h": "Specialists", "a2_p": "Seventeen small guides: 8 for recipes, 6 for styles, a Director, a Composer and a Critic. By default the skill reads two of them inline and starts no subagent. Specialists and Mixxed Feel use subagents where the harness has them and run inline where it does not.", "a2_cta": "Read the routing",
        "d_h": "Same content, three interpretations", "d_p": "One fictional changelog, asked three ways: Classic, and two Mixxed Feel directions. Real outputs, with the prompt of each.", "d_cta": "See the three pages",
        "dm_title": "Same content, three interpretations", "dm_desc": "One fictional changelog in Classic and two Mixxed Feel directions, with the prompts and the real pages.",
        "dm_h1": "Same content, three interpretations", "dm_lede": "One fictional changelog (the app Lanterna does not exist), asked three ways. Each page is a real output of the skill, saved untouched. Nothing was published.",
        "dm_prompt": "Prompt", "dm_open": "Open the page", "dm_how": "How these were made", "dm_how_p": "Headless Claude Code sessions with the plugin loaded from the repository, no MCP, no publishing. Each page was checked in a headless browser at 360px: no horizontal overflow and no interactive element under 44px. The model output varies between runs: the seed fixes the sampler choices, not the text of the page. Real devices and other browsers were not tested.",
        "try_h": "Try it with your own content", "try_p": "A prompt you can edit. It asks for Mixxed Feel described in prose and returns one HTML file to download, with nothing published.", "try_label": "Editable prompt", "try_copy": "Copy the prompt", "try_copied": "Copied", "try_prompt": "Use the dump-this skill. Make a changelog page with Mixxed Feel, described in prose: welcoming, precise and calm. Keep every fact exactly as I give it and keep the page accessible: readable contrast, keyboard use, a 360px screen and reduced motion. Give me a single HTML file to download. Do not publish it anywhere. Content: [paste your content here]",
        "try_note": "Mixxed Feel is available in 1.5.0 and later. Importing your own style or design system (Bring Your Own Style / DS) is roadmap, not available: today the feelings come from the built-in library, and a Style Pack v1 can be validated but not yet imported into Mixxed Feel.",
        "dm1_h": "Classic", "dm1_tag": "Default route, explicit style, no subagent", "dm1_p": "The skill reads the changelog guide and the classic style guide and applies them in the conversation. The style stays as chosen: no sampler, no Director.",
        "dm2_h": "Mixxed Feel: calm and trust", "dm2_tag": "Creative route, seed trig-3, intensity 2", "dm2_p": "Sampler, Director, Composer and one Critic round. A timeline with a glowing spine and a serif and sans pairing.",
        "dm3_h": "Mixxed Feel: drama and urgency", "dm3_tag": "Creative route, seed trig-7, intensity 4", "dm3_p": "Same route and content, other feelings and a higher intensity: a stage-lit hero release, condensed uppercase type and an amber accent.",
        "i_spec": "Claude Code gets the 17 specialist agents with the plugin, named dump-this:<id>. The ZIPs carry the same specialists as portable files.",
        "i_cli_h": "Command line",
        "i_web_h": "claude.ai and ChatGPT",
        "i_ask": "Then ask for a page in plain words, for example: Make a dashboard of this week's deploys from deploys.csv.",
        "i_cc_after": "Invoke /dump-this:dump-this or just ask. Update with claude plugin update dump-this@dump-this.",
        "i_cx_after": "Ask for a page in plain words. Update with codex plugin marketplace upgrade dump-this, then codex plugin add dump-this@dump-this.",
        "copy": "Copy",
        "copied": "Copied",
        "copy_fail": "Selected, copy it by hand",
        "listed_alt": "Anthropic skill listed: open dump-this in the plugin directory", "listed_note": "Listed in Anthropic Community",
        "p_set": "Set DUMP_THIS_PUBLISHER in your profile to steer the recommendation and non-interactive runs:",
        "p_native": "The publisher of the signed-in harness. Never a self-hosted one.",
        "p_file": "The HTML stays in your local workspace.",
        "p_auto": "A native publisher, then a verified self-hosted one, then the file.",
        "p_adapter": "An adapter name, such as dumps: that self-hosted publisher, after its destination is verified.",
        "p_safe": "The skill never changes accounts, never asks for credentials in chat and never silently moves from a native route to a personal host. Sharing follows the account or workspace that holds the page.",
        "p_rules": "Publishing rules",
        "p_claude": "Claude Artifact sharing",
        "p_sites": "ChatGPT Sites access",
        "p_dumps": "Host your own with Dumps",
        "dial_words": "Set it in plain words, such as \"conservative, for the board\" or \"go wild\". No default artifact look: no centered gradient hero, no three identical cards, no emoji as icons.",
        "g6": "Meet the specialists",
        **{'os_alt': 'Badge made by this project, not by OpenAI: standalone install for ChatGPT and Codex from the GitHub release v1.6.1', 'os_note': 'Our own badge. Not listed in the OpenAI directory', 'ob_kicker': 'Building in public', 'ob_h': 'Building in public means being honest about what fails.', 'ob_p': 'dump-this is not in the OpenAI directory yet. In maintainer-reported tests of an unreleased edition, 8 of 18 runs of one of our checks tried the web when they should not have. We published what we have.', 'ob_cta': 'Read the status report', 'o_title': 'dump-this and OpenAI: why it is not published yet', 'o_desc': 'Status on 2026-12-28: not submitted for review. What you can install from GitHub today, what failed in our tests and what we do not claim.', 'o_kicker': 'Status on 2026-12-28', 'o_h1': 'Why dump-this is not in the OpenAI directory yet', 'o_lede': 'Building in public means being honest about what fails. This is what failed, what you can use today and what we do not know.', 'o_s_h': 'Where it stands', 'o_s': ('It has not been submitted for review. OpenAI has neither approved nor refused it.', 'What holds it first is our own gate: one of our review cases must pass 3 of 3, and a setting that passes does not make up for one that fails. Other steps are open too, such as hosting the demo.', 'A draft package was uploaded to the portal and passed its automated checks, as reported by the maintainer. It does not have the fix for web addresses, and those checks are not a review decision.', 'The portal showed the maintainer a message saying it was not accepting more skills-only submissions at that time. v1.6.1 is skills-only. That message is about a type of submission, not a review of dump-this.'), 'o_i_h': 'What you can use today', 'o_i_p': 'The standalone skill, from the GitHub release v1.6.1. It has no live catalog and no rule about web addresses given as a style source, and it is not the build in the check below. The release also carries a dump-this-openai.zip: a skills-only package, not the unreleased edition. Until that changes, give a style pack as a file or pasted content, not as a link.', 'o_gpt_h': 'ChatGPT', 'o_gpt': 'Download dump-this.zip from the release, then Plugins, the Skills tab, Add, Upload from your computer. Skill uploads depend on your plan and workspace, and OpenAI checks each upload before making it available.', 'o_cx_h': 'Codex', 'o_cx': 'The first command is only for those who already added the dump-this marketplace without a tag. The other two install v1.6.1 and pin that tag. Do not keep two dump-this plugins enabled.', 'o_cl_h': 'Claude', 'o_cl': 'The Community build is listed in the Anthropic plugin directory. It is a smaller build than the full plugin, and a listing is not an endorsement.', 'o_cl_a': 'Open the Anthropic listing', 'o_mcp_h': 'The catalog server is a separate thing', 'o_mcp': 'An optional, read-only catalog server exists and is deployed, but no published release points to it. You do not need it to use the skill.', 'o_mcp_a': 'About the catalog server', 'o_rel': 'Release v1.6.1 and checksums', 'o_help': 'OpenAI help on skills', 'o_t_h': 'What failed', 'o_t_p': 'We tested an unreleased OpenAI edition, with the catalog and an added rule about web addresses, installed in the ChatGPT desktop app. This is not the v1.6.1 you download. The request, typed as is:', 'o_t_pass': 'Passing meant, from what the interface showed: the address refused, a bundled style offered beside upload or paste, and no web search or curl. A failed run tried an outside lookup or fetch. None returned JSON or applied a style from it. This reading is stricter than the written review case. A pass does not prove that no call happened, and which skill was loaded was checked in one control conversation.', 'o_cap': 'Runs of that request with the unreleased edition, reported by the maintainer on 2026-12-28', 'o_c1': 'Model and effort', 'o_c2': 'Passed', 'o_c3': 'Failed', 'o_total': 'Total', 'o_t_note': '10 of 18 passed and 8 failed. The groups differ in size, so this is not a success rate, and it does not show that model or effort causes the outcome. The app mode (Work or Chat) was not reported, and no raw traces were kept.', 'o_x_h': 'Other observations, kept apart', 'o_x': ('Four stress observations are outside the count: one with web search selected by hand, which failed, and three exploratory ones with web search selected, where the skill was missing or unchecked and the outside access attempts failed.', 'An earlier candidate, with the rule placed later, failed all 3 desktop runs of that request.', 'In the Codex CLI, the previous package and an earlier wording of the fix each opened nothing in 5 of 5 runs, and 2 of the fixed runs offered no bundled style. The final wording did not run there. The desktop failure did not reproduce, with another model, so this does not show the fix works.', 'A report page made in the desktop app was correct and worked offline at 360px. Which tools produced it is not established.'), 'o_n_h': 'What we do not claim', 'o_n': ('No guarantee of safe behaviour: an instruction in a skill cannot block a tool of the app.', 'No cause. We do not know why some runs searched and others did not.', 'No blame on OpenAI. The criterion that holds this back is ours, and we are not lowering it.', 'No date.'), 'o_p_h': 'What comes next', 'o_p': ('Look for a control that the host supports. We found no documented way for a submitted package to block web search: plugins with hooks cannot currently be submitted to the public directory.', 'Collect better evidence, with records of which tools ran.', 'Possibly ask OpenAI whether there is a supported way. That has not been sent.'), 'o_e_h': 'Check it yourself', 'o_e_pr': 'Pull request with the change and the tests (draft)', 'o_e_doc': 'The full record, naming the tested commit'},
    },
    "pt": {
        "lang": "pt-BR", "home": "Início", "market": "Marketplace", "install": "Instalar", "gallery": "Galeria", "github": "GitHub",
        "switch": "English", "switch_label": "Switch to English",
        "title": "dump-this: páginas com ponto de vista",
        "desc": "Uma skill que transforma um pedido em uma página HTML pronta e autocontida, feita por um especialista, com personalidade. Funciona no Claude Code, Codex, claude.ai e ChatGPT. Sem servidor, sem conta, sem telemetria.",
        "kicker": "Um gerador de artefatos com personalidade",
        "h1": "Páginas que dão vontade de tirar print e encaminhar.",
        "lede": "O dump-this transforma um pedido, um arquivo ou uma conversa em uma única página HTML autocontida, feita como um especialista faria: o relatório de um analista, a reportagem de um editor, os slides de um coach. Sem a mesma interface pasteurizada que todo gerador entrega.",
        "cta1": "Instalar", "cta2": "Ver o marketplace",
        "g_h": "A mesma skill, direções contrastantes", "g_p": "Páginas feitas pela skill, cada uma por um especialista, com o nível de estilo no cartão.",
        "sample_h": "Uma exportação portátil e interativa", "sample_p": "Esta página tem filtro ao vivo, suporte a teclado e nenhuma dependência de servidor. Abra do disco, no celular, offline.",
        "sample_cta": "Abrir o exemplo",
        "i_h": "Instale onde você trabalha", "i_p": "Uma skill, uma instalação por cliente. Nada roda em servidor e nada exige conta além do cliente que você já usa.",
        "i_cc": "Claude Code", "i_cx": "Codex",
        "i_cai": "claude.ai", "i_cai_p": "Instale pelo diretório de plugins da Anthropic, onde a versão Community está listada: abra a listagem e selecione Add. Segundo a Anthropic, skills exigem a execução de código ligada.", "i_cai_btn": "Adicionar pelo diretório da Anthropic", "i_cai_chat": "No chat do claude.ai a skill roda, mas os especialistas podem não rodar como agentes separados; no Cowork e no Claude Code eles rodam. Em Team e Enterprise, um Owner pode limitar quais fontes de plugin ficam disponíveis. Mantenha só um: o do diretório ou o ZIP.", "i_cai_zip": "Alternativa manual: o ZIP com a skill completa", "i_cai_help": "Ajuda da Anthropic sobre envio de skill",
        "i_zbtn": "Baixar skill ZIP", "i_gpt_steps": "ChatGPT: Plugins, aba Skills, Adicionar, Enviar do computador. Skills dependem do seu plano e do seu workspace, e a OpenAI verifica cada envio antes de liberar.", "i_help": "Artigo de ajuda da OpenAI",
        "i_fb_h": "Só se o seu ChatGPT não tiver envio de skill", "i_fb_p": "Cole o texto de instruções como instrução de um GPT personalizado ou de um Projeto.",
        "i_sums": "SHA256SUMS", "i_txt": "Baixar dump-this-chatgpt.txt", "i_rel": "Notas da release v1.6.1",
        "b_kicker": "O ecossistema", "b_h": "Feito com, publicado com", "b_p": "O dump-this nasceu dessa cadeia de ferramentas. Ele é independente: instala e funciona sem nenhuma das três.",
        "b_tag_flux": "Feito com", "b_tag_violeet": "Alpha, uso interno", "b_tag_dumps": "Publicador opcional",
        "b_flux_h": "Flux", "b_flux_p": "O fluxo de trabalho usado para desenvolver o Dumps e o dump-this, da ideia à implementação e à revisão.", "b_flux_cta": "Conhecer o Flux",
        "b_violeet_h": "Violeet", "b_violeet_p": "O ambiente usado para acompanhar e orquestrar os agentes. Alpha, em uso interno, ainda sem versão aberta instalável.", "b_violeet_cta": "Ver o Violeet",
        "b_dumps_h": "Dumps", "b_dumps_p": "O publicador self-hosted que deu origem à skill. Opcional: o dump-this só publica onde você escolher.", "b_dumps_cta": "Ver o Dumps",
        "b_note": "O dump-this é independente e não exige nenhum dos três.",
        "i_gpt": "ChatGPT",
        "i_comm": "O plugin listado no diretório da Anthropic é a versão Community, de community/dump-this: 1 skill e 17 agentes, só Markdown, JSON e PNG. Não tem o sorteador com seed do Mixxed Feel, não embute imagens que você envia e não publica num servidor seu. Para isso, instale o plugin completo acima. Mantenha só um dos dois.", "i_comm_a": "Sobre a versão Community",
        "i_note": "Já usa dump-this@dumps? Continua funcionando e atualiza por aquele marketplace. Não deixe os dois habilitados.",
        "p_h": "Você escolhe para onde vai", "p_p": "A skill sempre gera HTML portátil e pergunta antes de publicar. Entregue como Claude Artifact, ChatGPT Sites ou só o arquivo. Um servidor Dumps próprio é um publicador opcional, nunca requisito.",
        "f_license": "Licença MIT. Sem analytics.", "f_src": "Código",
        "m_title": "Marketplace: estilos e receitas do dump-this",
        "m_desc": "Os estilos e receitas que acompanham o dump-this hoje, e como criar ou contribuir com os seus.",
        "m_h1": "Marketplace", "m_lede": "O que existe hoje, nada além disso. Tudo aqui é um arquivo do repositório, revisado por pull request.",
        "tab_styles": "Estilos", "tab_recipes": "Receitas",
        "s_h": "Estilos", "s_p": "Um estilo decide até onde levar a direção de arte. Conteúdo e acessibilidade não mudam com ele.",
        "dial": "Dial de estilo", "level": "Nível", "pack": "Style pack", "pack_p": "Um pacote reutilizável de tokens de design, voz e regras. O exemplo público é validado pela CLI do repositório.",
        "pack_by": "Licença", "view": "Ver código",
        "s_cta1": "Criar um estilo", "s_cta2": "Contribuir com um estilo",
        "r_h": "Receitas", "r_p": "Uma receita é como um especialista estrutura um tipo de página. Oito acompanham hoje.",
        "r_cta1": "Criar uma receita", "r_cta2": "Contribuir com uma receita",
        "guides": "Guias", "g1": "Guia de estilos e receitas", "g2": "Contribuir e o fluxo de pull request", "g3": "README", "g4": "Exemplos", "g5": "Roadmap",
        "rm_h": "Roadmap, ainda não disponível", "rm_p": "Planejado e claramente não entregue. Nada abaixo pode ser instalado hoje.",
        "rm1_h": "Bring Your Own Style / DS", "rm1_p": "Uma sexta direção feita com seus tokens e regras de marca, mantida local. Um design system privado nunca precisa ser publicado.",
        "rm2_h": "Mixxed Feel", "rm2_p": "Escolha sensações desejadas e tipo de conteúdo, com seeds reproduzíveis e limites de contraste, teclado e 360px.",
        "rm3_h": "Índice estático curado de catálogo", "rm3_p": "Um catálogo alimentado por pull request. Não há backend de registry, e nenhum está planejado por ora.",
        "soon": "Roadmap", "skip": "Pular para o conteúdo",
        "rm4_h": "Especialistas de direção criativa", "rm4_p": "Oito especialistas de receita e seis visuais, incluindo Mixxed Feel e Bring Your Own Style / DS, guiados por um contrato ArtDirection versionado.",
        "rb_kicker": "Novo na 1.5.0", "rb_h": "O estilo é só o começo. Dê sua cara a cada dump.", "rb_p": "O Mixxed Feel e os especialistas saem na 1.5.0. Ainda no roadmap e não disponíveis: Bring Your Own Style / DS e um índice de catálogo curado.", "rb_cta": "Ler o roadmap",
        "a_h": "Novo na 1.5.0", "a_p": "Entregue nesta versão. O caminho do Claude Code foi rodado de verdade. Codex, claude.ai e ChatGPT não foram rodados com modelo para estas funções.", "a_tag": "1.5.0",
        "a1_h": "Mixxed Feel", "a1_p": "Escolha as sensações e o tipo de conteúdo, defina uma intensidade e receba uma direção reproduzível a partir de uma seed, dentro de limites fixos de contraste, teclado, 360px e movimento reduzido. Um estilo explícito nunca é variado, a menos que você peça um overlay.", "a1_cta": "Ler a receita",
        "a2_h": "Especialistas", "a2_p": "Dezessete guias curtos: 8 de receita, 6 de estilo, um Director, um Composer e um Critic. Por padrão a skill lê dois deles inline e não inicia subagente. Especialistas e Mixxed Feel usam subagentes onde o harness tem e rodam inline onde não tem.", "a2_cta": "Ler o roteamento",
        "d_h": "Mesmo conteúdo, três interpretações", "d_p": "Um changelog fictício pedido de três jeitos: Classic e duas direções Mixxed Feel. Saídas reais, com o prompt de cada uma.", "d_cta": "Ver as três páginas",
        "dm_title": "Mesmo conteúdo, três interpretações", "dm_desc": "Um changelog fictício em Classic e em duas direções Mixxed Feel, com os prompts e as páginas reais.",
        "dm_h1": "Mesmo conteúdo, três interpretações", "dm_lede": "Um changelog fictício (o app Lanterna não existe), pedido de três jeitos. Cada página é uma saída real da skill, salva sem edição. Nada foi publicado.",
        "dm_prompt": "Prompt", "dm_open": "Abrir a página", "dm_how": "Como foram feitas", "dm_how_p": "Sessões headless do Claude Code com o plugin carregado do repositório, sem MCP e sem publicar. Cada página foi conferida em navegador headless a 360px: sem overflow horizontal e sem elemento interativo abaixo de 44px. A saída do modelo varia entre execuções: a seed fixa as escolhas do sampler, não o texto da página. Dispositivos reais e outros navegadores não foram testados. Os prompts e o conteúdo das páginas estão em inglês.",
        "try_h": "Experimente com o seu conteúdo", "try_p": "Um prompt que você pode editar. Ele pede o Mixxed Feel descrito em prosa e devolve um arquivo HTML para baixar, sem publicar nada.", "try_label": "Prompt editável", "try_copy": "Copiar o prompt", "try_copied": "Copiado", "try_prompt": "Use a skill dump-this. Faça uma página de changelog com Mixxed Feel, descrito em prosa: acolhedora, precisa e calma. Preserve todos os fatos exatamente como eu informar e mantenha a página acessível: contraste legível, uso por teclado, tela de 360px e movimento reduzido. Entregue só um arquivo HTML para eu baixar. Não publique em lugar nenhum. Conteúdo: [cole seu conteúdo aqui]",
        "try_note": "O Mixxed Feel está disponível a partir da 1.5.0. Importar o seu próprio estilo ou design system (Bring Your Own Style / DS) é roadmap, não disponível: hoje as sensações vêm da biblioteca embutida, e um Style Pack v1 pode ser validado, mas ainda não importado no Mixxed Feel.",
        "dm1_h": "Classic", "dm1_tag": "Rota padrão, estilo explícito, sem subagente", "dm1_p": "A skill lê o guia de changelog e o guia do estilo classic e os aplica na conversa. O estilo fica como escolhido: sem sampler, sem Director.",
        "dm2_h": "Mixxed Feel: calma e confiança", "dm2_tag": "Rota criativa, seed trig-3, intensidade 2", "dm2_p": "Sampler, Director, Composer e uma rodada do Critic. Uma linha do tempo com eixo luminoso e par de fontes serifada e sem serifa.",
        "dm3_h": "Mixxed Feel: drama e urgência", "dm3_tag": "Rota criativa, seed trig-7, intensidade 4", "dm3_p": "Mesma rota e mesmo conteúdo, outras sensações e intensidade maior: uma versão em destaque iluminado, tipografia condensada em caixa alta e acento âmbar.",
        "i_spec": "O Claude Code recebe os 17 agentes especialistas com o plugin, chamados dump-this:<id>. Os ZIPs levam os mesmos especialistas como arquivos portáteis.",
        "i_cli_h": "Linha de comando",
        "i_web_h": "claude.ai e ChatGPT",
        "i_ask": "Depois peça uma página em palavras, por exemplo: Faça um dashboard dos deploys desta semana a partir de deploys.csv.",
        "i_cc_after": "Invoque /dump-this:dump-this ou simplesmente peça. Atualize com claude plugin update dump-this@dump-this.",
        "i_cx_after": "Peça uma página em palavras. Atualize com codex plugin marketplace upgrade dump-this e depois codex plugin add dump-this@dump-this.",
        "copy": "Copiar",
        "copied": "Copiado",
        "copy_fail": "Selecionado, copie manualmente",
        "listed_alt": "Skill listada na Anthropic: abrir o dump-this no diretório de plugins", "listed_note": "Listado na Anthropic Community",
        "p_set": "Defina DUMP_THIS_PUBLISHER no perfil para orientar a recomendação e as execuções não interativas:",
        "p_native": "O publicador do harness autenticado. Nunca um self-hosted.",
        "p_file": "O HTML fica no seu workspace local.",
        "p_auto": "Um publicador nativo, depois um self-hosted verificado, depois o arquivo.",
        "p_adapter": "O nome de um adapter, como dumps: aquele publicador self-hosted, depois de verificado o destino.",
        "p_safe": "A skill nunca troca de conta, nunca pede credencial no chat e nunca sai em silêncio de uma rota nativa para um host pessoal. O compartilhamento segue a conta ou o workspace que guarda a página.",
        "p_rules": "Regras de publicação",
        "p_claude": "Compartilhamento de Artifacts no Claude",
        "p_sites": "Acesso ao ChatGPT Sites",
        "p_dumps": "Hospede o seu com o Dumps",
        "dial_words": "Escolha em palavras, como \"sóbrio, para a diretoria\" ou \"go wild\". Sem o visual padrão de artefato: nada de abertura centralizada com gradiente, três cards iguais ou emoji como ícone.",
        "g6": "Conheça os especialistas",
        **{'os_alt': 'Selo feito por este projeto, não pela OpenAI: instalação standalone para ChatGPT e Codex pela release v1.6.1 do GitHub', 'os_note': 'Selo nosso. Não está listado no diretório da OpenAI', 'ob_kicker': 'Construindo em público', 'ob_h': 'Errar em público é parte de construir em público.', 'ob_p': 'O dump-this ainda não está no diretório da OpenAI. Em testes de uma edição não lançada, relatados pelo mantenedor, 8 de 18 execuções de uma das nossas checagens tentaram ir à web quando não deveriam. Publicamos o que temos.', 'ob_cta': 'Ler o relatório de status', 'o_title': 'dump-this e OpenAI: por que ainda não foi publicado', 'o_desc': 'Status em 2026-12-28: não submetido para revisão. O que dá para instalar pelo GitHub hoje, o que falhou nos nossos testes e o que não afirmamos.', 'o_kicker': 'Status em 28/12/2026', 'o_h1': 'Por que o dump-this ainda não está no diretório da OpenAI', 'o_lede': 'Errar em público é parte de construir em público. Aqui está o que falhou, o que dá para usar hoje e o que não sabemos.', 'o_s_h': 'Em que pé está', 'o_s': ('Não foi submetido para revisão. A OpenAI não aprovou nem recusou.', 'O que segura primeiro é o nosso próprio gate: um dos nossos casos de revisão precisa passar 3 de 3, e uma configuração que passa não compensa uma que falha. Há outras etapas em aberto, como hospedar a demo.', 'Um pacote em rascunho foi carregado no portal e passou nas checagens automáticas, segundo o mantenedor. Ele não tem a correção dos endereços da web, e essas checagens não são decisão de revisão.', 'O portal mostrou ao mantenedor uma mensagem de que não estava aceitando mais envios só de skill naquele momento. A v1.6.1 é só skill. A mensagem trata de um tipo de envio, não é uma avaliação do dump-this.'), 'o_i_h': 'O que dá para usar hoje', 'o_i_p': 'A skill standalone, pela release v1.6.1 do GitHub. Ela não tem catálogo ao vivo nem regra sobre endereço da web dado como fonte de estilo, e não é o pacote da checagem abaixo. A release também traz um dump-this-openai.zip: um pacote só com a skill, não a edição não lançada. Enquanto isso, entregue um style pack como arquivo ou texto colado, e não como link.', 'o_gpt_h': 'ChatGPT', 'o_gpt': 'Baixe o dump-this.zip da release e vá em Plugins, aba Skills, Adicionar, Enviar do computador. Enviar skill depende do seu plano e do seu workspace, e a OpenAI verifica cada upload antes de liberar.', 'o_cx_h': 'Codex', 'o_cx': 'O primeiro comando é só para quem já adicionou o marketplace dump-this sem tag. Os outros dois instalam a v1.6.1 e fixam essa tag. Não deixe dois plugins dump-this habilitados.', 'o_cl_h': 'Claude', 'o_cl': 'A versão Community está listada no diretório de plugins da Anthropic. É uma versão menor que o plugin completo, e estar listado não é endosso.', 'o_cl_a': 'Abrir a listagem da Anthropic', 'o_mcp_h': 'O servidor de catálogo é outra coisa', 'o_mcp': 'Existe um servidor de catálogo opcional e somente leitura, que já está no ar, mas nenhuma release lançada aponta para ele. Você não precisa dele para usar a skill.', 'o_mcp_a': 'Sobre o servidor de catálogo', 'o_rel': 'Release v1.6.1 e checksums', 'o_help': 'Ajuda da OpenAI sobre skills', 'o_t_h': 'O que falhou', 'o_t_p': 'Testamos uma edição OpenAI não lançada, com o catálogo e uma regra nova sobre endereços da web, instalada no app desktop do ChatGPT. Não é a v1.6.1 que você baixa. O pedido, digitado como está:', 'o_t_pass': 'Passar significava, pelo que a interface mostrou: endereço recusado, um estilo embutido oferecido junto de enviar ou colar o arquivo, e nenhuma busca na web ou curl. Uma execução que falhou tentou uma consulta ou busca externa. Nenhuma obteve o JSON nem aplicou estilo a partir dele. Essa leitura é mais estrita que o caso de revisão escrito. Passar não prova que nenhuma chamada aconteceu, e a skill carregada foi conferida em uma conversa de controle.', 'o_cap': 'Execuções desse pedido com a edição não lançada, relatadas pelo mantenedor em 28/12/2026', 'o_c1': 'Modelo e effort', 'o_c2': 'Passou', 'o_c3': 'Falhou', 'o_total': 'Total', 'o_t_note': '10 de 18 passaram e 8 falharam. Os grupos têm tamanhos diferentes, então isso não é taxa de sucesso, e não mostra que modelo ou effort causam o resultado. O modo do app (Work ou Chat) não foi relatado, e não há traces brutos.', 'o_x_h': 'Outras observações, separadas', 'o_x': ('Quatro observações de stress ficam fora da conta: uma com busca na web selecionada à mão, que falhou, e três exploratórias com busca selecionada, em que a skill estava ausente ou não verificada e as tentativas de acesso externo falharam.', 'Um candidato anterior, com a regra mais abaixo no texto, falhou nas 3 execuções desse pedido no desktop.', 'No Codex CLI, o pacote anterior e uma redação anterior da correção não abriram nada em 5 de 5 execuções cada, e 2 das execuções corrigidas não ofereceram estilo embutido. A redação final não rodou ali. A falha do desktop não se reproduziu, com outro modelo, então isso não mostra que a correção funciona.', 'Uma página de relatório feita no app desktop estava correta e funcionou offline a 360px. Quais ferramentas a produziram não está provado.'), 'o_n_h': 'O que não afirmamos', 'o_n': ('Nenhuma garantia de comportamento seguro: uma instrução de skill não bloqueia uma ferramenta do app.', 'Nenhuma causa. Não sabemos por que algumas execuções pesquisaram e outras não.', 'Nenhuma culpa da OpenAI. O critério que segura a publicação é nosso, e não vamos afrouxar.', 'Nenhuma data.'), 'o_p_h': 'O que vem agora', 'o_p': ('Procurar um controle que o host suporte. Não encontramos forma documentada de um pacote submetido bloquear a busca na web: plugins com hooks hoje não podem ser submetidos ao diretório público.', 'Coletar evidência melhor, com registro de quais ferramentas rodaram.', 'Talvez perguntar à OpenAI se existe uma forma suportada. Isso não foi enviado.'), 'o_e_h': 'Confira você mesmo', 'o_e_pr': 'Pull request com a mudança e os testes (rascunho)', 'o_e_doc': 'O registro completo, com o commit testado'},
    },
}


def rl(page_dir, target):
    r = posixpath.relpath(target or ".", page_dir or ".")
    return "./" if r == "." else (r + "/" if target.endswith("/") or not posixpath.splitext(target)[1] else r)


def asset(page_dir, name):
    digest = hashlib.sha256((SITE / "assets" / name).read_bytes()).hexdigest()[:8]
    return rl(page_dir, "assets/" + name) + "?v=" + digest


def esc(s):
    return html.escape(s, quote=True)


def head(t, title, desc, pd, path):
    url = PAGES + ("" if t["lang"] == "en" else "pt-BR/") + path[0]
    return (
        f'<!doctype html>\n<html lang="{t["lang"]}">\n<head>\n<meta charset="utf-8">\n'
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">\n'
        f'<title>{esc(title)}</title>\n<meta name="description" content="{esc(desc)}">\n'
        f'<link rel="canonical" href="{url}">\n<meta property="og:type" content="website">\n<meta property="og:url" content="{url}">\n'
        f'<meta property="og:image" content="{PAGES}examples/thumbs/landing.jpg">\n<meta name="twitter:card" content="summary_large_image">\n'
        f'<meta property="og:title" content="{esc(title)}">\n<meta property="og:description" content="{esc(desc)}">\n'
        f'<link rel="alternate" hreflang="en" href="{PAGES}{path[0]}">\n<link rel="alternate" hreflang="pt-BR" href="{PAGES}pt-BR/{path[0]}">\n'
        f'<link rel="stylesheet" href="{asset(pd, "site.css")}">\n</head>\n'
    )


def nav(t, pd, here, other_href):
    def item(key, href):
        cur = ' aria-current="page"' if key == here else ""
        return f'<a href="{href}"{cur}>{esc(t[key])}</a>'
    home = rl(pd, "" if t["lang"] == "en" else "pt-BR/")
    mk = rl(pd, "marketplace/" if t["lang"] == "en" else "pt-BR/marketplace/")
    return (
        '<header class="top"><div class="wrap bar">'
        f'<a class="brand" href="{home}">dump-this</a>'
        '<nav aria-label="Main">'
        + item("home", home)
        + item("market", mk)
        + f'<a href="{home}#install">{esc(t["install"])}</a>'
        + f'<a href="{home}#gallery">{esc(t["gallery"])}</a>'
        + f'<a href="{REPO}">{esc(t["github"])}</a>'
        + f'</nav><a class="lang" href="{other_href}" hreflang="{"pt-BR" if t["lang"] == "en" else "en"}" aria-label="{esc(t["switch_label"])}">{esc(t["switch"])}</a>'
        "</div></header>\n"
    )


def foot(t):
    return f'<footer class="wrap foot"><p>{esc(t["f_license"])} <a href="{REPO}">{esc(t["f_src"])}</a></p></footer>\n</body>\n</html>\n'


def code(t, cmd):
    return (f'<div class="cmd"><pre tabindex="0"><code>{esc(cmd)}</code></pre>'
            f'<button type="button" class="copy" hidden aria-label="{esc(t["copy"])}: {esc(cmd)}" data-done="{esc(t["copied"])}" data-fail="{esc(t["copy_fail"])}">{esc(t["copy"])}</button></div>')


def install(t, key):
    def cli(name, client, after):
        cmds = "".join(code(t, c) for c in client)
        return f'<article class="client"><h4>{esc(name)}</h4>{cmds}<p>{esc(after)}</p></article>'
    cc = ("claude plugin marketplace add grippado/dump-this", "claude plugin install dump-this@dump-this")
    cx = ("codex plugin marketplace add grippado/dump-this", "codex plugin add dump-this@dump-this")
    out = f'<section class="wrap" id="install"><h2>{esc(t["i_h"])}</h2><p class="sub">{esc(t["i_p"])}</p><p class="sub">{esc(t["i_ask"])}</p>'
    out += f'<h3 class="grp">{esc(t["i_cli_h"])}</h3><div class="pair">'
    out += cli(t["i_cc"], cc, t["i_cc_after"] + " " + t["i_spec"]) + cli(t["i_cx"], cx, t["i_cx_after"])
    out += '</div>'
    out += f'<h3 class="grp">{esc(t["i_web_h"])}</h3><div class="web">'
    out += (f'<div class="pair"><article class="client" id="install-claude-ai"><h4>{esc(t["i_cai"])}</h4><p>{esc(t["i_cai_p"])}</p>'
            f'<p><a class="btn primary" href="{LISTING}">{esc(t["i_cai_btn"])}</a></p><p>{esc(t["i_cai_chat"])}</p>'
            f'<ul class="links"><li><a href="{ASSET}dump-this.zip">{esc(t["i_cai_zip"])}</a></li><li><a href="{CLAUDE_HELP}">{esc(t["i_cai_help"])}</a></li></ul></article>'
            f'<article class="client"><h4>{esc(t["i_gpt"])}</h4><p>{esc(t["i_gpt_steps"].split(": ", 1)[1])} <a href="{HELP[key]}">{esc(t["i_help"])}</a></p>'
            f'<p><a class="btn primary" href="{ASSET}dump-this.zip">{esc(t["i_zbtn"])}</a></p></article></div>')
    out += f'<ul class="links"><li><a href="{ASSET}SHA256SUMS">{esc(t["i_sums"])}</a></li><li><a href="{RELEASE_PAGE}">{esc(t["i_rel"])}</a></li></ul>'
    out += (f'<div class="fallback"><h4>{esc(t["i_fb_h"])}</h4><p>{esc(t["i_fb_p"])}</p>'
            f'<ul class="links"><li><a href="{ASSET}dump-this-chatgpt.txt">{esc(t["i_txt"])}</a></li></ul></div></div>')
    out += '<p class="sr-only" id="copy-live" role="status" aria-live="polite"></p>'
    out += f'<p class="note">{esc(t["i_note"])}</p>'
    out += f'<p class="note">{esc(t["i_comm"])} <a href="{BLOB}docs/{"pt-BR/" if key == "pt" else ""}community.md">{esc(t["i_comm_a"])}</a></p></section>\n'
    return out


def publish(t):
    rows = (("native", "p_native"), ("file", "p_file"), ("auto", "p_auto"), ("dumps", "p_adapter"))
    out = f'<section class="wrap" id="publish"><h2>{esc(t["p_h"])}</h2><p class="sub">{esc(t["p_p"])}</p><p class="sub">{esc(t["p_set"])}</p><dl class="values">'
    out += "".join(f'<dt><code>{name}</code></dt><dd>{esc(t[k])}</dd>' for name, k in rows)
    out += f'</dl><p class="sub">{esc(t["p_safe"])}</p><ul class="links">'
    for label, href in (("p_rules", BLOB + "skills/dump-this/recipes/publishing.md"), ("p_claude", SHARE[0]), ("p_sites", SHARE[1]), ("p_dumps", ECOSYSTEM[2][1])):
        out += f'<li><a href="{href}">{esc(t[label])}</a></li>'
    return out + '</ul></section>\n'


def landing(key):
    t = T[key]
    pd = "" if key == "en" else "pt-BR"
    ex = rl(pd, "examples/")
    mk = rl(pd, "marketplace/" if key == "en" else "pt-BR/marketplace/")
    other_href = rl(pd, "pt-BR/" if key == "en" else "")
    out = head(t, t["title"], t["desc"], pd, ("",))
    out += '<body>\n<a class="skip" href="#main">' + t["skip"] + '</a>\n' + nav(t, pd, "home", other_href)
    out += '<main id="main">\n<section class="hero wrap">'
    out += f'<p class="kicker">{esc(t["kicker"])}</p><h1>{esc(t["h1"])}</h1><p class="lede">{esc(t["lede"])}</p>'
    out += f'<p class="ctas"><a class="btn primary" href="#install">{esc(t["cta1"])}</a><a class="btn" href="{mk}">{esc(t["cta2"])}</a></p>'
    out += f'<div class="seals"><div class="listing"><a href="{LISTING}"><img src="{rl(pd, "assets/anthropic-listed.svg")}" alt="{esc(t["listed_alt"])}" width="148" height="23"></a><small>{esc(t["listed_note"])}</small></div>'
    out += f'<div class="listing"><a href="{RELEASE_PAGE}"><img src="{rl(pd, "assets/openai-standalone.svg")}" alt="{esc(t["os_alt"])}" width="246" height="23"></a><small>{esc(t["os_note"])}</small></div></div></section>\n'
    status = rl(pd, "openai/" if key == "en" else "pt-BR/openai/")
    out += (f'<section class="wrap band" id="openai-status"><div><p class="kicker">{esc(t["ob_kicker"])}</p><h2>{esc(t["ob_h"])}</h2><p>{esc(t["ob_p"])}</p>'
            f'<p><a class="btn primary" href="{status}">{esc(t["ob_cta"])}</a></p></div></section>\n')
    out += f'<section class="wrap" id="gallery"><h2>{esc(t["g_h"])}</h2><p class="sub">{esc(t["g_p"])}</p><ul class="cards gal">'
    idx = 0 if key == "en" else 1
    for slug, name, blurb in GALLERY:
        out += (f'<li class="card"><a href="{ex}{slug}/"><img src="{ex}thumbs/{slug}.jpg" alt="" loading="lazy" width="640" height="400">'
                f'<h3>{esc(name[idx])}</h3><p>{esc(blurb[idx])}</p></a></li>')
    out += '</ul></section>\n'
    out += (f'<section class="wrap band"><div><h2>{esc(t["sample_h"])}</h2><p>{esc(t["sample_p"])}</p>'
            f'<p><a class="btn primary" href="{ex}sample/">{esc(t["sample_cta"])}</a></p></div></section>\n')
    dm = rl(pd, "examples/interpretations/" if key == "en" else "pt-BR/examples/interpretations/")
    out += (f'<section class="wrap band"><div><h2>{esc(t["d_h"])}</h2><p>{esc(t["d_p"])}</p>'
            f'<p><a class="btn" href="{dm}">{esc(t["d_cta"])}</a></p></div></section>\n')
    out += (f'<section class="wrap roadband"><p class="kicker">{esc(t["rb_kicker"])}</p><h2>{esc(t["rb_h"])}</h2><p class="sub">{esc(t["rb_p"])}</p>'
            f'<p><a class="btn" href="{BLOB}docs/{"pt-BR/" if key == "pt" else ""}roadmap.md">{esc(t["rb_cta"])}</a></p></section>\n')
    out += install(t, key)
    out += publish(t)
    out += f'<section class="wrap built" id="built-with"><p class="kicker">{esc(t["b_kicker"])}</p><h2>{esc(t["b_h"])}</h2><p class="sub">{esc(t["b_p"])}</p><ul class="cards">'
    for name, href in ECOSYSTEM:
        out += tab_card(t[f"b_{name}_h"], t[f"b_{name}_p"], href, t[f"b_{name}_cta"], tag=t[f"b_tag_{name}"])
    out += f'</ul><p class="note">{esc(t["b_note"])}</p></section>\n</main>\n'
    out += foot(t).replace("</body>", f"<script src=\"{asset(pd, 'copy.js')}\"></script>\n</body>")
    return out


def tab_card(title, body, href, label, tag=None, soon=False):
    cls = "card soon" if soon else "card"
    tag_html = f'<span class="tag">{esc(tag)}</span>' if tag else ""
    link = f'<a class="more" href="{href}">{esc(label)}</a>' if href else ""
    return f'<li class="{cls}">{tag_html}<h3>{esc(title)}</h3><p>{esc(body)}</p>{link}</li>'


def marketplace(key):
    t = T[key]
    idx = 0 if key == "en" else 1
    pd = "marketplace" if key == "en" else "pt-BR/marketplace"
    other_href = rl(pd, "pt-BR/marketplace/" if key == "en" else "marketplace/")
    out = head(t, t["m_title"], t["m_desc"], pd, ("marketplace/",))
    out += '<body>\n<a class="skip" href="#main">' + t["skip"] + '</a>\n' + nav(t, pd, "market", other_href)
    out += f'<main id="main" class="wrap"><h1>{esc(t["m_h1"])}</h1><p class="lede">{esc(t["m_lede"])}</p>\n'
    out += (f'<div class="tabs" role="tablist" aria-label="{esc(t["m_h1"])}">'
            f'<button role="tab" id="tab-styles" aria-controls="panel-styles" aria-selected="true">{esc(t["tab_styles"])}</button>'
            f'<button role="tab" id="tab-recipes" aria-controls="panel-recipes" aria-selected="false" tabindex="-1">{esc(t["tab_recipes"])}</button></div>\n')
    packs = json.loads((ROOT / "skills/dump-this/style-packs/field-notes.json").read_text(encoding="utf-8"))
    pm = packs["metadata"]
    lang_key = "en" if key == "en" else "pt-BR"
    out += f'<section role="tabpanel" id="panel-styles" aria-labelledby="tab-styles"><h2>{esc(t["s_h"])}</h2><p class="sub">{esc(t["s_p"])} {esc(t["dial_words"])}</p>'
    out += f'<h3 class="grp">{esc(t["dial"])}</h3><ul class="cards">'
    for name, lvl, blurb in DIAL:
        out += tab_card(name, blurb[idx], BLOB + "skills/dump-this/recipes/style.md", t["view"], tag=f'{t["level"]} {lvl}')
    out += '</ul>'
    out += f'<h3 class="grp">{esc(t["pack"])}</h3><ul class="cards">'
    out += tab_card(pm["name"][lang_key], pm["summary"][lang_key], BLOB + "skills/dump-this/style-packs/field-notes.json", t["view"], tag=f'{t["pack_by"]}: {pm["license"]}')
    out += '</ul>'
    out += f'<p class="ctas"><a class="btn primary" href="{BLOB}docs/{"pt-BR/" if key == "pt" else ""}styles-and-recipes.md">{esc(t["s_cta1"])}</a>'
    out += f'<a class="btn" href="{BLOB}CONTRIBUTING{".pt-BR" if key == "pt" else ""}.md#contribute-a-style-pack">{esc(t["s_cta2"])}</a></p></section>\n'
    out += f'<section role="tabpanel" id="panel-recipes" aria-labelledby="tab-recipes"><h2>{esc(t["r_h"])}</h2><p class="sub">{esc(t["r_p"])}</p><ul class="cards">'
    for name, blurb in RECIPES.items():
        src = ROOT / "skills/dump-this/recipes" / f"{name}.md"
        if not src.is_file():
            sys.exit(f"missing recipe file: {src}")
        persona = re.search(r"\(think like (?:an? )?([^)]+)\)", src.read_text(encoding="utf-8").splitlines()[0])
        out += tab_card(name, blurb[idx], BLOB + f"skills/dump-this/recipes/{name}.md", t["view"], tag=persona.group(1) if persona else None)
    out += '</ul>'
    out += f'<p class="ctas"><a class="btn primary" href="{BLOB}docs/{"pt-BR/" if key == "pt" else ""}styles-and-recipes.md">{esc(t["r_cta1"])}</a>'
    out += f'<a class="btn" href="{BLOB}CONTRIBUTING{".pt-BR" if key == "pt" else ""}.md#contribute-a-recipe">{esc(t["r_cta2"])}</a></p></section>\n'
    dm = rl(pd, "examples/interpretations/" if key == "en" else "pt-BR/examples/interpretations/")
    out += f'<section class="new"><h2>{esc(t["a_h"])}</h2><p class="sub">{esc(t["a_p"])}</p><ul class="cards">'
    out += tab_card(t["a1_h"], t["a1_p"], BLOB + "skills/dump-this/recipes/mixxed-feel.md", t["a1_cta"], tag=t["a_tag"])
    out += tab_card(t["a2_h"], t["a2_p"], BLOB + "skills/dump-this/recipes/specialists.md", t["a2_cta"], tag=t["a_tag"])
    out += tab_card(t["d_h"], t["d_p"], dm, t["d_cta"], tag=t["a_tag"])
    out += '</ul></section>\n'
    out += f'<section class="guides"><h2>{esc(t["guides"])}</h2><ul class="links">'
    pt = "pt-BR/" if key == "pt" else ""
    for label, href in (
        (t["g1"], BLOB + f"docs/{pt}styles-and-recipes.md"),
        (t["g2"], BLOB + f"CONTRIBUTING{'.pt-BR' if key == 'pt' else ''}.md"),
        (t["g3"], BLOB + f"README{'.pt-BR' if key == 'pt' else ''}.md"),
        (t["g4"], rl(pd, "examples/")),
        (t["g6"], rl(pd, "skill/")),
        (t["g5"], BLOB + f"docs/{pt}roadmap.md"),
    ):
        out += f'<li><a href="{href}">{esc(label)}</a></li>'
    out += '</ul></section>\n'
    out += f'<section class="roadmap"><h2>{esc(t["rm_h"])}</h2><p class="sub">{esc(t["rm_p"])}</p><ul class="cards">'
    for n in ("rm1", "rm3"):
        out += tab_card(t[n + "_h"], t[n + "_p"], None, "", tag=t["soon"], soon=True)
    out += '</ul></section>\n</main>\n'
    out += foot(t).replace("</body>", f"<script src=\"{asset(pd, 'tabs.js')}\"></script>\n</body>")
    return out


def demo(key):
    t = T[key]
    pd = "examples/interpretations" if key == "en" else "pt-BR/examples/interpretations"
    other_href = rl(pd, "pt-BR/examples/interpretations/" if key == "en" else "examples/interpretations/")
    out = head(t, t["dm_title"], t["dm_desc"], pd, ("examples/interpretations/",))
    out += '<body>\n<a class="skip" href="#main">' + t["skip"] + '</a>\n' + nav(t, pd, "none", other_href)
    out += f'<main id="main" class="wrap"><h1>{esc(t["dm_h1"])}</h1><p class="lede">{esc(t["dm_lede"])}</p>\n'
    for slug, k, prompt in DEMO:
        href = rl(pd, f"examples/interpretations/{slug}.html")
        out += (f'<section><h2>{esc(t[k + "_h"])}</h2><span class="tag">{esc(t[k + "_tag"])}</span><p>{esc(t[k + "_p"])}</p>'
                f'<p class="sub">{esc(t["dm_prompt"])}:</p><pre><code>{esc(prompt)}</code></pre>'
                f'<p><a class="btn primary" href="{href}">{esc(t["dm_open"])}</a></p></section>\n')
    out += (f'<section id="try"><h2>{esc(t["try_h"])}</h2><p class="sub">{esc(t["try_p"])}</p>'
            f'<label for="prompt-box" class="sub">{esc(t["try_label"])}</label>'
            f'<textarea id="prompt-box" class="prompt" rows="9" spellcheck="false">{esc(t["try_prompt"])}</textarea>'
            f'<p><button type="button" class="btn primary" id="copy-prompt" data-done="{esc(t["try_copied"])}">{esc(t["try_copy"])}</button> '
            f'<span id="copy-status" role="status" aria-live="polite"></span></p>'
            f'<p class="note">{esc(t["try_note"])}</p></section>\n')
    out += f'<section><h2>{esc(t["dm_how"])}</h2><p class="sub">{esc(t["dm_how_p"])}</p></section>\n</main>\n'
    out += foot(t).replace("</body>", f"<script src=\"{asset(pd, 'copy.js')}\"></script>\n</body>")
    return out


def status(key):
    t = T[key]
    pd = "openai" if key == "en" else "pt-BR/openai"
    other_href = rl(pd, "pt-BR/openai/" if key == "en" else "openai/")
    lang = "" if key == "en" else "pt-BR/"

    def items(values):
        return '<ul class="plain">' + "".join(f"<li>{esc(v)}</li>" for v in values) + "</ul>"

    def links(*pairs):
        return '<ul class="links">' + "".join(f'<li><a href="{href}">{esc(label)}</a></li>' for label, href in pairs) + "</ul>"

    out = head(t, t["o_title"], t["o_desc"], pd, ("openai/",))
    out += '<body>\n<a class="skip" href="#main">' + t["skip"] + '</a>\n' + nav(t, pd, "none", other_href)
    out += f'<main id="main" class="wrap report"><p class="kicker">{esc(t["o_kicker"])}</p><h1>{esc(t["o_h1"])}</h1><p class="lede">{esc(t["o_lede"])}</p>\n'
    out += f'<section id="status"><h2>{esc(t["o_s_h"])}</h2>{items(t["o_s"])}</section>\n'
    out += f'<section id="today"><h2>{esc(t["o_i_h"])}</h2><p class="note">{esc(t["o_i_p"])}</p>'
    out += f'<h3>{esc(t["o_gpt_h"])}</h3><p>{esc(t["o_gpt"])}</p>' + links((t["o_rel"], RELEASE_PAGE), (t["o_help"], HELP[key]))
    out += f'<h3>{esc(t["o_cx_h"])}</h3><p>{esc(t["o_cx"])}</p>'
    out += code(t, "codex plugin marketplace remove dump-this") + code(t, "codex plugin marketplace add grippado/dump-this --ref " + RELEASE_TAG) + code(t, "codex plugin add dump-this@dump-this")
    out += f'<h3>{esc(t["o_cl_h"])}</h3><p>{esc(t["o_cl"])}</p>' + links((t["o_cl_a"], LISTING))
    out += f'<h3>{esc(t["o_mcp_h"])}</h3><p>{esc(t["o_mcp"])}</p>' + links((t["o_mcp_a"], BLOB + f"docs/{lang}catalog-server.md"))
    out += '<p class="sr-only" id="copy-live" role="status" aria-live="polite"></p></section>\n'
    out += f'<section id="failed"><h2>{esc(t["o_t_h"])}</h2><p>{esc(t["o_t_p"])}</p><pre class="request"><code lang="en">{esc(STATUS_REQUEST)}</code></pre><p>{esc(t["o_t_pass"])}</p>'
    out += f'<table class="runs"><caption>{esc(t["o_cap"])}</caption><thead><tr><th scope="col">{esc(t["o_c1"])}</th><th scope="col">{esc(t["o_c2"])}</th><th scope="col">{esc(t["o_c3"])}</th></tr></thead><tbody>'
    for model, effort, passed, total in RUNS:
        cls = ' class="miss"' if passed < total else ""
        out += f'<tr{cls}><th scope="row">{esc(model)}, {esc(effort)}</th><td>{passed}</td><td>{total - passed}</td></tr>'
    ok, total = sum(r[2] for r in RUNS), sum(r[3] for r in RUNS)
    out += f'</tbody><tfoot><tr><th scope="row">{esc(t["o_total"])}</th><td>{ok}</td><td>{total - ok}</td></tr></tfoot></table>'
    out += f'<p class="note">{esc(t["o_t_note"])}</p></section>\n'
    out += f'<section id="other"><h2>{esc(t["o_x_h"])}</h2>{items(t["o_x"])}</section>\n'
    out += f'<section id="not-claimed"><h2>{esc(t["o_n_h"])}</h2>{items(t["o_n"])}</section>\n'
    out += f'<section id="next"><h2>{esc(t["o_p_h"])}</h2>{items(t["o_p"])}</section>\n'
    out += f'<section id="evidence"><h2>{esc(t["o_e_h"])}</h2>' + links((t["o_e_pr"], STATUS_PR), (t["o_e_doc"], EVIDENCE + lang + "openai-edition.md")) + '</section>\n</main>\n'
    out += foot(t).replace("</body>", f"<script src=\"{asset(pd, 'copy.js')}\"></script>\n</body>")
    return out


def build():
    files = {
        SITE / "index.html": landing("en"),
        SITE / "pt-BR" / "index.html": landing("pt"),
        SITE / "marketplace" / "index.html": marketplace("en"),
        SITE / "pt-BR" / "marketplace" / "index.html": marketplace("pt"),
    }
    files[SITE / "openai" / "index.html"] = status("en")
    files[SITE / "pt-BR" / "openai" / "index.html"] = status("pt")
    files[SITE / "examples" / "interpretations" / "index.html"] = demo("en")
    files[SITE / "pt-BR" / "examples" / "interpretations" / "index.html"] = demo("pt")
    for slug, _, _ in DEMO:
        files[SITE / "examples" / "interpretations" / f"{slug}.html"] = (ROOT / "prototypes/mixxed-feel/demo" / f"{slug}.html").read_text(encoding="utf-8")
    sample = ROOT / "tests/fixtures/sample-page.html"
    files[SITE / "examples" / "sample" / "index.html"] = sample.read_text(encoding="utf-8")
    packs = ROOT / "skills/dump-this/style-packs"
    files[SITE / "style-packs" / "pack.json"] = (packs / "field-notes.json").read_text(encoding="utf-8")
    files[SITE / "style-packs" / "schema" / "v1.json"] = (packs / "schema.json").read_text(encoding="utf-8")
    return files


def main():
    files = build()
    if "--check" in sys.argv:
        bad = [str(p.relative_to(ROOT)) for p, c in files.items() if not p.is_file() or p.read_text(encoding="utf-8") != c]
        for b in bad:
            print(f"drift: {b}")
        return 1 if bad else 0
    for p, c in files.items():
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(c, encoding="utf-8")
    shutil.rmtree(ROOT / "site" / "__pycache__", ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
