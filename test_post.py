import io
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import call, patch
from urllib.error import HTTPError

import post


class PostTests(unittest.TestCase):
    def test_selected_file_must_be_in_queue(self):
        with patch.dict(post.os.environ, {"IG_POST_FILENAME": "../outside.jpg"}), \
             patch.object(post.sys, "argv", ["post.py", "--force"]), \
             patch.object(post, "call") as api, \
             self.assertRaisesRegex(SystemExit, "queue"):
            post.main()
        api.assert_not_called()

    def test_check_only_reads_account_and_limit_even_with_force(self):
        with patch.dict(post.os.environ, {"IG_USER_ID": "account"}), \
             patch.object(post.sys, "argv", ["post.py", "--check", "--force"]), \
             patch.object(post, "call", side_effect=[{"username": "monkey"}, {"data": []}]) as api, \
             patch.object(post.Path, "glob") as queue, redirect_stdout(io.StringIO()):
            post.main()
        self.assertEqual(api.call_args_list, [
            call("GET", "account", fields="id,username"),
            call("GET", "account/content_publishing_limit", fields="quota_usage,config"),
        ])
        queue.assert_not_called()

    def test_api_block_is_explained_without_retry(self):
        body = b'{"error":{"message":"API access blocked.","code":200,"error_subcode":5258005}}'
        error = HTTPError("https://graph.facebook.com/account/media", 400, "Bad Request", {}, io.BytesIO(body))
        stderr = io.StringIO()
        with patch.dict(post.os.environ, {"IG_TOKEN": "test-token"}), \
             patch.object(post.urllib.request, "urlopen", side_effect=error) as request, \
             redirect_stderr(stderr), self.assertRaisesRegex(SystemExit, "5258005"):
            post.call("POST", "account/media")
        request.assert_called_once()
        self.assertIn("Meta", stderr.getvalue())

    def test_non_json_http_error_keeps_original_diagnostic(self):
        error = HTTPError("https://graph.facebook.com/account", 502, "Bad Gateway", {}, io.BytesIO(b"Bad Gateway"))
        with patch.dict(post.os.environ, {"IG_TOKEN": "test-token"}), \
             patch.object(post.urllib.request, "urlopen", side_effect=error), \
             self.assertRaisesRegex(SystemExit, "502 Bad Gateway"):
            post.call("GET", "account")


if __name__ == "__main__":
    unittest.main()
