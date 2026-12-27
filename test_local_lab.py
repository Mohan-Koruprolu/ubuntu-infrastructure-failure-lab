import unittest
from local_lab import run

class LocalLabTests(unittest.TestCase):
    def test_outage_and_recovery(self):
        self.assertTrue(run()["verified"])
