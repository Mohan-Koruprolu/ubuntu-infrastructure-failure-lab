import json, subprocess, sys, unittest

class LabCLI(unittest.TestCase):
    def test_failure_recovery_report(self):
        result=subprocess.run([sys.executable,"local_lab.py"],capture_output=True,text=True,timeout=15)
        self.assertEqual(result.returncode,0,result.stderr)
        report=json.loads(result.stdout)
        self.assertTrue(report["baseline"]["ok"])
        self.assertFalse(report["outage"]["ok"])
        self.assertTrue(report["recovery"]["ok"])
