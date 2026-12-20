// site.js: mark the item of the index that is on show, set the title of the viewer,
// and point the link "Open this item in its own tab" at the item.
// The page works without this script, because every item is an ordinary link with the viewer as its target.
(function () {
  var links = document.querySelectorAll('.index a');
  var title = document.getElementById('viewer-title');
  var own = document.getElementById('viewer-own');
  // Mark one link as shown and update the bar of the viewer.
  function show(link) {
    links.forEach(function (other) { other.classList.remove('shown'); });
    link.classList.add('shown');
    title.textContent = link.textContent;
    own.setAttribute('href', link.getAttribute('href'));
  }
  links.forEach(function (link) {
    link.addEventListener('click', function () { show(link); });
  });
  // Start with the first item.
  if (links.length) { show(links[0]); }
})();
