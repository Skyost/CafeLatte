// Dates such as « vendredi 20 novembre » start with a capital when they head a list.
/// Capitalizes the first letter, so that dates such as « vendredi 20 novembre » can head a list.
String capitalized(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
