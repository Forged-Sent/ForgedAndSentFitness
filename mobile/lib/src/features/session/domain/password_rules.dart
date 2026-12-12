/// What a new password must be (the approved sign-in design: "Minimum 8
/// characters and a common-password check").
///
/// How the common-password check is done was not designed (FNS-005, "Not
/// verified in this design"). Built here: a list of the most common
/// passwords kept in the app, checked without regard to letter case, so no
/// password leaves the phone to be checked. Firebase Authentication refuses
/// a password shorter than six characters on its own; this check is the
/// app's, before anything is sent.
library;

/// The fewest characters a new password may have.
const int minimumPasswordLength = 8;

/// Why a new password is refused, or null if it is not.
String? newPasswordProblem(String password) {
  if (password.length < minimumPasswordLength) {
    return 'Use at least $minimumPasswordLength characters.';
  }
  if (isCommonPassword(password)) {
    return 'That password is one of the most common. Choose another.';
  }
  return null;
}

/// Whether [password] is on the list of common passwords, in any case.
bool isCommonPassword(String password) =>
    _common.contains(password.toLowerCase());

/// Common passwords of eight characters or more, the kind that lists of
/// leaked passwords put at the top. Shorter ones are refused for their
/// length already.
const Set<String> _common = <String>{
  '12345678',
  '123456789',
  '1234567890',
  '12345678910',
  '87654321',
  '11111111',
  '00000000',
  '88888888',
  '1q2w3e4r',
  '1q2w3e4r5t',
  '1qaz2wsx',
  'qwertyuiop',
  'qwerty123',
  'qwerty12',
  'asdfghjkl',
  'zxcvbnm1',
  'password',
  'password1',
  'password12',
  'password123',
  'passw0rd',
  'p@ssw0rd',
  'p@ssword',
  'iloveyou',
  'iloveyou1',
  'sunshine',
  'princess',
  'football',
  'football1',
  'baseball',
  'basketball',
  'superman',
  'starwars',
  'whatever',
  'trustno1',
  'letmein1',
  'welcome1',
  'welcome123',
  'abc12345',
  'abcd1234',
  'abcdefgh',
  'computer',
  'michelle',
  'jennifer',
  'jordan23',
  'liverpool',
  'chocolate',
  'internet',
  'mustang1',
  'shadow12',
  'master12',
  'dragon12',
  'monkey12',
  'freedom1',
  'blessed1',
  'jesus123',
  'jesuslovesme',
  'godisgood',
  'faithful',
  'christian',
  'forgedandsent',
  'changeme',
  'admin123',
  'administrator',
  'loveyou1',
  'babygirl',
  'qazwsxedc',
  'aaaaaaaa',
  'zzzzzzzz',
};
