import type { ButtonPassThroughOptions } from 'openvue/button'
import type { MessagePassThroughOptions } from 'openvue/message'

/** Connect OpenVue's semantic buttons to the shared Café Latte surfaces. */
const button: ButtonPassThroughOptions = {
  root({ props, instance }) {
    const text = props.variant === 'text' || props.text
    const flat = text || props.variant === 'link' || props.link
    const outlined = props.variant === 'outlined' || props.outlined
    const iconOnly = text && (props.icon || instance.$slots.icon) && !props.label && !props.badge
    return {
      class: {
        'button': !flat,
        'primary': !flat && !outlined && (!props.severity || props.severity === 'primary'),
        'text-button': flat && !iconOnly,
        'icon-button': iconOnly,
        'small': props.size === 'small'
      }
    }
  }
}

// Routine feedback is announced politely. Only errors should interrupt a screen reader.
const message: MessagePassThroughOptions = {
  root({ props }) {
    const error = props.severity === 'error'
    return {
      'class': error ? 'alert' : 'notice',
      'role': error ? 'alert' : 'status',
      'aria-live': error ? 'assertive' : 'polite'
    }
  },
  text: 'message-body'
}

const menu = { root: 'latte-menu' }

const select = {
  root: 'latte-select',
  overlay: 'latte-select-overlay',
  pcFilterContainer: { root: 'input-with-icon' },
  pcFilterIconContainer: { root: { 'class': 'select-filter-icon', 'aria-hidden': true } }
}

export default {
  button,
  message,
  menu,
  contextmenu: menu,
  accordionpanel: { root: 'latte-accordion-panel' },
  checkbox: { root: 'latte-checkbox' },
  selectbutton: { root: 'seg' },
  select
}
