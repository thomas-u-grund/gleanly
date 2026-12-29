// copy buttons, the menu on small screens, and the filter of the sources table
document.querySelectorAll("pre.code").forEach(function (pre) {
  var b = document.createElement("button");
  b.className = "copy"; b.type = "button"; b.textContent = "Copy";
  b.addEventListener("click", function () {
    var text = pre.querySelector("code").textContent;
    var done = function () { b.textContent = "Copied"; setTimeout(function () { b.textContent = "Copy"; }, 1500); };
    if (navigator.clipboard) { navigator.clipboard.writeText(text).then(done); return; }
    var t = document.createElement("textarea"); t.value = text; document.body.appendChild(t); t.select();
    document.execCommand("copy"); t.remove(); done();
  });
  pre.appendChild(b);
});
var menu = document.querySelector(".menu"), side = document.querySelector(".side");
menu.addEventListener("click", function () { menu.setAttribute("aria-expanded", side.classList.toggle("open")); });
var filter = document.getElementById("filter");
if (filter) filter.addEventListener("input", function () {
  var q = filter.value.toLowerCase();
  document.querySelectorAll("main ul.parts li").forEach(function (li) { li.style.display = li.textContent.toLowerCase().indexOf(q) >= 0 ? "" : "none"; });
  document.querySelectorAll("main table tr").forEach(function (tr) {
    if (!tr.querySelector("th")) tr.style.display = tr.textContent.toLowerCase().indexOf(q) >= 0 ? "" : "none";
  });
});
var errfilter = document.getElementById("errfilter");
if (errfilter) errfilter.addEventListener("input", function () {
  var q = errfilter.value.toLowerCase();
  document.querySelectorAll("details.err").forEach(function (d) {
    d.style.display = d.textContent.toLowerCase().indexOf(q) >= 0 ? "" : "none";
  });
});
// a link to a folded part opens it
function unfold() {
  var t = location.hash && document.getElementById(location.hash.slice(1));
  for (; t; t = t.parentElement) if (t.tagName === "DETAILS") t.open = true;
}
window.addEventListener("hashchange", unfold);
unfold();
// the Stata | R switch: remembered on this computer
function setLang(l) {
  document.documentElement.dataset.lang = l;
  try { localStorage.setItem("gly-lang", l); } catch (e) {}
  document.querySelectorAll(".switch button").forEach(function (b) { b.setAttribute("aria-pressed", b.dataset.set === l); });
}
document.querySelectorAll(".switch button").forEach(function (b) { b.addEventListener("click", function () { setLang(b.dataset.set); }); });
setLang(document.documentElement.dataset.lang);
// a link to something in the other language switches to it
function showTarget() {
  var t = location.hash && document.getElementById(location.hash.slice(1));
  var box = t && t.closest(".lang-st, .lang-r");
  if (box) { setLang(box.classList.contains("lang-r") ? "r" : "st"); t.scrollIntoView(); }
}
window.addEventListener("hashchange", showTarget);
showTarget();
