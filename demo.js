const buttons = document.querySelectorAll(".switcher button");
for (const button of buttons) {
  button.onclick = () => {
    const shot = document.querySelector("#shot");
    shot.src = button.dataset.image;
    shot.alt = button.dataset.alt;
    document.querySelector("#zoom").href = button.dataset.image;
    for (const other of buttons) other.setAttribute("aria-pressed", String(button === other));
  };
}
