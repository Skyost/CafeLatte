import type { ButtonPassThroughOptions } from 'openvue/button'
import type { MessagePassThroughOptions } from 'openvue/message'

/**
 * Map OpenVue variants and icon slots to the existing action styles. A text
 * button is icon-only when it supplies an icon and has neither label nor badge.
 * Severity colors are applied by the shared SCSS using OpenVue’s DOM attributes.
 */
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
      'class': ['latte-message', error ? 'alert' : 'notice'],
      'role': error ? 'alert' : 'status',
      'aria-live': error ? 'assertive' : 'polite'
    }
  },
  content: 'message-content',
  text: 'message-body'
}

/**
 * Shared surface for popup and context menus, including overlays teleported outside their invoking
 * component.
 */
const menu = { root: 'latte-menu' }

/**
 * Style the trigger and the teleported options panel separately. The decorative
 * search icon is hidden from assistive technology. The field supplies the
 * accessible name for the filter input.
 */
const select = {
  root: 'latte-select',
  overlay: 'latte-select-overlay',
  pcFilterContainer: { root: 'input-with-icon' },
  pcFilterIconContainer: { root: { 'class': 'select-filter-icon', 'aria-hidden': true } }
}

/**
 * Pass-through preset loaded by the Nuxt layer in unstyled mode. Keys identify
 * OpenVue components and their rendered parts. Their classes are defined in the
 * shared base and OpenVue stylesheets so both applications render the same controls.
 */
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
