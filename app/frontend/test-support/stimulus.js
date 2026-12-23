// Test double of @hotwired/stimulus, which only the importmap provides: reads
// the targets and values of a controller from the DOM, without any lifecycle.
export class Controller {
  constructor(element, identifier) {
    this.element = element
    this.identifier = identifier
    this.constructor.targets.forEach((name) => this.defineTarget(name))
    Object.entries(this.constructor.values).forEach(([name, type]) => this.defineValue(name, type))
  }

  defineTarget(name) {
    const all = () => [...this.element.querySelectorAll(`[data-${this.identifier}-target='${name}']`)]
    Object.defineProperty(this, `${name}Target`, { get: () => all()[0] })
    Object.defineProperty(this, `${name}Targets`, { get: all })
  }

  defineValue(name, type) {
    const attribute = `data-${this.identifier}-${name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`)}-value`
    const read = () => this.element.getAttribute(attribute)
    Object.defineProperty(this, `${name}Value`, { get: () => (type === Object ? JSON.parse(read()) : type(read())) })
  }
}
