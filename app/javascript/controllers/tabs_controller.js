import { Controller } from "@hotwired/stimulus"

// Alterna entre as abas do formulário de risco (Activo, Responsable, ...).
// Puramente visual: cada aba já é seu próprio <form> independente, então
// trocar de aba nunca descarta dados não salvos de outra aba.
export default class extends Controller {
  static targets = ["tab", "panel"]

  connect() {
    if (window.location.hash) {
      const name = window.location.hash.slice(1)
      this.show(name)
    }
  }

  select(event) {
    this.show(event.currentTarget.dataset.tabName)
  }

  show(name) {
    this.tabTargets.forEach((tab) => {
      const active = tab.dataset.tabName === name
      tab.classList.toggle("tab-active", active)
    })
    this.panelTargets.forEach((panel) => {
      panel.hidden = panel.dataset.tabName !== name
    })
    history.replaceState(null, "", `#${name}`)
  }
}
