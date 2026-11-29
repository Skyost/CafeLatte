module.exports = {
  extends: [
    'stylelint-config-standard-scss',
    'stylelint-config-recommended-vue/scss'
  ],
  plugins: ['@stylistic/stylelint-plugin'],
  rules: {
    '@stylistic/scss/block-opening-brace-newline-after': 'always',
    '@stylistic/scss/declaration-block-semicolon-newline-after': 'always',
    '@stylistic/scss/block-closing-brace-newline-before': 'always',
    '@stylistic/scss/indentation': 2,
    'at-rule-no-unknown': null,
    'scss/at-rule-no-unknown': true,
    'scss/no-global-function-names': null,
    'function-no-unknown': [
      true,
      {
        ignoreFunctions: ['lighten', 'darken']
      }
    ],
    'color-function-notation': null
  }
}
