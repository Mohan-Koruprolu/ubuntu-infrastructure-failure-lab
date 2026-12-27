import unittest
from endpoints import ready_count

class EndpointTests(unittest.TestCase):
    def test_null_endpoints_during_outage(self):
        self.assertEqual(ready_count({"items":[{"endpoints":None}]}),0)
    def test_ready_and_unready(self):
        self.assertEqual(ready_count({"items":[{"endpoints":[
            {"conditions":{"ready":True}},{"conditions":{"ready":False}},
            {"conditions":None}]}]}),1)
    def test_invalid_response_not_outage(self):
        with self.assertRaises(KeyError):
            ready_count({"kind":"Status"})
