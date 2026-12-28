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
  document.querySelectorAll("main table tr").forEach(function (tr) {
    if (!tr.querySelector("th")) tr.style.display = tr.textContent.toLowerCase().indexOf(q) >= 0 ? "" : "none";
  });
});
