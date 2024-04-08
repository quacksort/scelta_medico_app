extension StringCasingExtension on String {
  String toCapitalized() =>
      length > 0 ? '${this[0].toUpperCase()}${substring(1).toLowerCase()}' : '';
  String toTitleCase() => replaceAll(RegExp(' +'), ' ')
      .split(' ')
      .map((str) => str.length > 2 && !preposizioni.contains(str.toLowerCase())
          ? '${str[0].toUpperCase()}${str.substring(1).toLowerCase()}'
          : str.toLowerCase())
      .map((str) => str.startsWith('D\'')
          ? '${str[0].toLowerCase()}\'${str[2].toUpperCase()}${str.substring(3).toLowerCase()}'
          : str)
      .join(' ');

  //TODO: sistemare apostrofi
}

var preposizioni = ['sul', 'sull'];
