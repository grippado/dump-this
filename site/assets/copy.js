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
