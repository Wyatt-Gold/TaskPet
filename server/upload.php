<?php
// Saves the signed-in user's profile picture as pfp/<uid>.jpg.
// Lives at ~/public_html/eoy/upload.php on UTCS.
// The app sends a normal multipart form: a "token" field with the user's
// Firebase ID token and a "photo" file field with a JPEG. UTCS's web server
// blocks raw image POSTs (403) and bodies of 128 KB or more (413), so the
// form format and a small image are both required.

$API_KEY = 'AIzaSyA6rpk8DCrpBRPjeA1jHQQpn-g7IHBhQTY'; // Firebase client key, not a secret
$BUNDLE_ID = 'wyattgolden.EOY-Project';

function fail($code, $message) {
    header('Content-Type: text/plain', true, $code);
    exit($message);
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') fail(405, 'POST only');

// Ask Google who this token belongs to. The uid comes from Google's answer,
// never from the client, so a user can only ever write their own picture.
$token = isset($_POST['token']) ? $_POST['token'] : '';
$context = stream_context_create(array('http' => array(
    'method' => 'POST',
    'header' => "Content-Type: application/json\r\nX-Ios-Bundle-Identifier: " . $BUNDLE_ID,
    'content' => json_encode(array('idToken' => $token)),
    'ignore_errors' => true,
    'timeout' => 10,
)));
$lookup = @file_get_contents(
    'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' . $API_KEY, false, $context);
if ($lookup === false) fail(502, 'could not reach Google to verify token');
$data = json_decode($lookup, true);
$uid = isset($data['users'][0]['localId']) ? $data['users'][0]['localId'] : '';
if (!preg_match('/^[A-Za-z0-9]{1,128}$/', $uid)) fail(401, 'invalid token');

if (!isset($_FILES['photo']) || $_FILES['photo']['error'] !== UPLOAD_ERR_OK) fail(400, 'no photo');
$tmp = $_FILES['photo']['tmp_name'];
$info = @getimagesize($tmp);
if (!$info || $info[2] !== IMAGETYPE_JPEG) fail(400, 'not a JPEG');

// Move into place under a temp name, then rename, so a failed write never
// leaves a half-written picture behind.
$dir = dirname(__FILE__) . '/pfp';
if (!move_uploaded_file($tmp, "$dir/$uid.tmp")) fail(500, 'could not save (check pfp/ permissions)');
chmod("$dir/$uid.tmp", 0644);
rename("$dir/$uid.tmp", "$dir/$uid.jpg");
echo 'ok';
