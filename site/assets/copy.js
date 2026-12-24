(function () {
  var btn = document.getElementById('copy-prompt');
  var box = document.getElementById('prompt-box');
  var status = document.getElementById('copy-status');
  if (!btn || !box) return;
  btn.addEventListener('click', function () {
    var done = function () { status.textContent = btn.getAttribute('data-done'); };
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(box.value).then(done, function () { box.select(); });
    } else {
      box.select();
    }
  });
})();
(function () {
  var live = document.getElementById('copy-live');
  [].slice.call(document.querySelectorAll('.cmd .copy')).forEach(function (btn) {
    var code = btn.parentNode.querySelector('code');
    var label = btn.textContent;
    var timer;
    var say = function (text) {
      btn.textContent = text;
      if (live) { live.textContent = ''; setTimeout(function () { live.textContent = text; }, 50); }
      clearTimeout(timer);
      timer = setTimeout(function () { btn.textContent = label; if (live) live.textContent = ''; }, 3000);
    };
    var fail = function () {
      var range = document.createRange();
      range.selectNodeContents(code);
      var sel = window.getSelection();
      sel.removeAllRanges();
      sel.addRange(range);
      say(btn.getAttribute('data-fail'));
    };
    btn.hidden = false;
    btn.addEventListener('click', function () {
      if (!navigator.clipboard || !navigator.clipboard.writeText) return fail();
      navigator.clipboard.writeText(code.textContent).then(function () { say(btn.getAttribute('data-done')); }, fail);
    });
  });
})();
