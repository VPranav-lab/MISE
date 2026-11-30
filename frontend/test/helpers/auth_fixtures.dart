/// Sample payloads taken from docs/api/MISE_Authentication_API.md §5.
Map<String, dynamic> userJson({bool verified = true}) => {
  'id': '1',
  'username': 'alex_morgan',
  'firstName': 'Alex',
  'lastName': 'Morgan',
  'email': 'alex@example.com',
  'emailVerified': verified,
};

Map<String, dynamic> personalWorkspaceJson() => {
  'mode': 'PERSONAL',
  'workspaceId': '1',
  'personalWorkspaceId': '1',
  'household': null,
};

Map<String, dynamic> sessionData({
  String access = 'jwt-1',
  String refresh = 'r1',
}) => {
  'user': userJson(),
  'workspace': personalWorkspaceJson(),
  'session': {
    'id': '1',
    'accessToken': access,
    'refreshToken': refresh,
    'tokenType': 'Bearer',
    'expiresInSeconds': 900,
  },
};
