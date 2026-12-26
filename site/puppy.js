const puppy = document.getElementById("puppy");
const picture = puppy.querySelector("img");
const say = document.getElementById("say");
const pictures = [0, 1, 2, 3, 4, 5].map((layer) => `img/layer-${layer}.webp`);
const last = pictures.length - 1;
let layer = 2;

function show() {
  picture.src = pictures[layer];
  picture.alt = layer === last ? "拼好的積木小狗" : "拼到一半的積木小狗，星星停在下一層要放的位置";
  say.textContent = layer === last ? "拼好了！再按一下，從頭拼" : "按一下小狗，疊上一層";
}

addEventListener("load", () => { for (const source of pictures) new Image().src = source; });
puppy.addEventListener("click", () => {
  layer = (layer + 1) % pictures.length;
  show();
});
