"""Checks for Exercise 11 – Data Normalization, Clipping, Scrubbing and Binning.

The notebook calls the functions in this file in the "✅ Check" cells and in the 🔮 / 🔍 answer cells.
Expected results are stored as digests (hashes), not as numbers – you have to work them out yourself.
If you get a new version of this file after `git pull`, re-run the cells of section 0.
"""
import base64
import hashlib

import numpy as np
import pandas as pd

_EXPECTED = {'t2_dup': 'c54a69d7ac2718cd',
 't2_oor': '4e342a466a55c267',
 't2_ph': 'bfaebe9224036e33',
 't3_med': 'da7d02fd96a34676',
 't3_pm1': '4c810cfcaf2ed4d4',
 't4_max': '434b4a40183659ff',
 't5_cyl': '81812858f5391852',
 't5_inf': '7383790fb72943e3',
 't5_med': '8e1d0e421bbf4702',
 't5_skew': 'bde5be6ae5a361f0',
 't6_min': 'f55230061f5697ee',
 't6_n': '20af4e0e979578d5',
 't6_n_left': '5bb759cb367625ac',
 't7_custom': '467d3f95c71995c0',
 't7_custom_right': 'd6aca0cbdba6d3fd',
 't7_freq': '6d36ec9d11a84573',
 't7_width': 'bc05bd75ebf7a11b'}

_ANSWERS = {'1.C': {'hints': {'286b1b59643874d7': 'YSB1bml0IGNvbnZlcnNpb24gb25seSB3cml0ZXMgdGhlIHNhbWUgZmFjdCBpbiBhbm90aGVyIHVuaXQg4oCTIHRoZSBzbGlkZXMgb24gZGF0YSBzdGFuZGFyZGl6YXRpb24gbGlzdCAnY29udmVydGluZyB1bml0cyAobWlsZXMgdG8ga2lsb21ldHJlcyknLiBOb3JtYWxpemF0aW9uIHdvdWxkIGJlIGUuZy4gYSB6LXNjb3JlIG9mIHRoZSBjb25zdW1wdGlvbi4=',
                   '2a909858da1dc9ba': 'dGhlIGRhdGUgaXMgdGhlIHNhbWUgZGF5IOKAkyBvbmx5IGl0cyB3cml0dGVuIGZvcm1hdCBjaGFuZ2VzLg==',
                   '2ad08530c50b08ea': 'b25seSB0aGUgd3JpdHRlbiBmb3JtIGNoYW5nZXMgKHNwYWNlcywgY2FwaXRhbCBsZXR0ZXIpIOKAkyB0aGUgbWVhbmluZyBhbmQgdGhlICd2YWx1ZScgYXJlIHRoZSBzYW1lLg==',
                   '705267df1da3e92d': 'YSB6LXNjb3JlIGtlZXBzIHRoZSBtZWFuaW5nIGJ1dCBwdXRzIHRoZSBudW1iZXIgb24gYW5vdGhlciBzY2FsZSDigJMgdGhhdCBpcyBub3JtYWxpemF0aW9uLg==',
                   'c66793ef4fde2e95': 'c3BsaXR0aW5nIGEgdGFibGUgaW50byB0YWJsZXMgY2hhbmdlcyB0aGUgU1RSVUNUVVJFIOKAkyB0aGF0IGlzIGRhdGFiYXNlIG5vcm1hbGl6YXRpb24u',
                   'd2e99034919cbbc5': 'dGhlIGxvZ2FyaXRobSBwdXRzIHRoZSBudW1iZXIgb24gYW5vdGhlciBzY2FsZSDigJMgdGhhdCBpcyBub3JtYWxpemF0aW9uIChsb2cgc2NhbGluZyku',
                   'f43d4cdf9a8fd126': 'dGhlIHJlc3VsdCBpcyBhIGNhdGVnb3J5LCBub3QgYSBudW1iZXIgb24gYW5vdGhlciBzY2FsZSDigJMgdGhhdCBpcyBiaW5uaW5nIChkaXNjcmV0aXphdGlvbiku',
                   'fe267b730e32956b': 'bm8gdGFibGUgY2hhbmdlcyDigJMgdGhlIHNhbWUgZmFjdCBpcyB3cml0dGVuIGluIGFub3RoZXIgdW5pdC4='},
         'kind': 'seq',
         'n': 7,
         'options': 'SNBD',
         'pos': ['4ea69dd1a16a227d',
                 '86e53ad60f3a5596',
                 'c26cbcea384b43e3',
                 'e21579f4753f74a5',
                 '894c3210b4d16833',
                 '24dcb94ee0549ea9',
                 'e7bda39f3ae34a73'],
         'why': 'VW5pdHMsIGZvcm1hdHMgYW5kIG5hbWVzICgxLCA0LCA3KSBhcmUgc3RhbmRhcmRpemF0aW9uIOKAkyB0aGUgZmFjdCBzdGF5cyB0aGUgc2FtZSwgb25seSB0aGUgd2F5IGl0IGlzIHdyaXR0ZW4gY2hhbmdlcy4gei1zY29yZSBhbmQgbG9nICgyLCAzKSBhcmUgbm9ybWFsaXphdGlvbiwgYSBjYXRlZ29yeSAoNikgaXMgYmlubmluZywgYW5kIHNwbGl0dGluZyB0YWJsZXMgKDUpIGlzIGRhdGFiYXNlIG5vcm1hbGl6YXRpb24u'},
 '3.P': {'hints': {'1577e62c54c75a13': 'dGhpbmsgYWJvdXQgdGhlIGZvcm11bGE6IHgg4oiSIG1pbiBpcyBkaXZpZGVkIGJ5IG1heCDiiJIgbWluID0gMzU0IOKIkiAxMiA9IDM0Mi4gV2hlcmUgZG9lcyBhIGNhciB3aXRoIDI2IE1QRyBsYW5kPw==',
                   '3f0b39aa09447e6e': 'Y2xvc2VyLCBidXQgY29tcHV0ZSAwLjIgw5cgMzQyICsgMTI6IHdoaWNoIGhpZ2h3YXkgTVBHIGlzIHRoZSBib3JkZXIgb2YgMC4yPyBIb3cgbWFueSBjYXJzIGhhdmUgbW9yZT8=',
                   'a7405723fbf1da80': 'dGhpbmsgYWJvdXQgdGhlIGZvcm11bGE6IHgg4oiSIG1pbiBpcyBkaXZpZGVkIGJ5IG1heCDiiJIgbWluID0gMzU0IOKIkiAxMiA9IDM0Mi4gV2hlcmUgZG9lcyBhIGNhciB3aXRoIDI2IE1QRyBsYW5kPw=='},
         'kind': 'letter',
         'ok': 'c190eecb51cadfa4',
         'options': 'ABCD',
         'why': 'MC4yIGNvcnJlc3BvbmRzIHRvIDEyICsgMC4yIMOXIDM0MiDiiYggODAgTVBHIOKAkyBvbmx5IHRoZSBlbGVjdHJpYyBjYXJzIGFuZCB0aGUgZXJyb3IgYXJlIGFib3ZlIGl0LiBPbmUgZXh0cmVtZSB2YWx1ZSBzcXVlZXplcyA5OSAlIG9mIHRoZSBjYXJzIGludG8gWzAsIDAuMl0sIG1vc3Qgb2YgdGhlbSBiZWxvdyAwLjEu'},
 '4.P': {'hints': {'3560b3c717857ab5': 'MyBpcyB0aGUgdXN1YWwgdGhyZXNob2xkIGZvciBhbiBvdXRsaWVyLCBub3QgdGhlIHZhbHVlLiBUaGUgc3RhbmRhcmQgZGV2aWF0aW9uIGlzIGFib3V0IDkgTVBHIGFuZCB0aGUgbWVhbiBhYm91dCAyNy4=',
                   '96f4baab567beb5d': 'Y29tcHV0ZSBpdDogKDM1NCDiiJIgMjcpIC8gOSDiiYggPw==',
                   'e5e905623bc4194e': 'dGhlIHotc2NvcmUgaXMgY29tcHV0ZWQgZm9yIGFueSBudW1iZXIg4oCTIGl0IGRvZXMgbm90IGtub3cgdGhlIHZhbHVlIGlzIGFuIGVycm9yLiBUaGF0IGlzIHRoZSBwcm9ibGVtLg=='},
         'kind': 'letter',
         'ok': '713c068081250b3f',
         'options': 'ABCD',
         'why': 'KDM1NCDiiJIgMjYuNikgLyA4Ljkg4omIIDM3LiBUaGUgei1zY29yZSBoYXBwaWx5IGNvbXB1dGVzIGFueSBudW1iZXIg4oCTIGl0IGNhbm5vdCB0ZWxsIGFuIGVycm9yIGZyb20gYSByZWFsIGV4dHJlbWUu'},
 '5.C': {'hints': {'69d1ced6657d8fa8': 'ZWxlY3RyaWMgY2FycyBoYXZlIDAgY3lsaW5kZXJzIOKAkyBsbigwKSA9IC1pbmYu',
                   'f549ac9687d94618': 'ei1zY29yZXMgYXJlIG5lZ2F0aXZlIGZvciBldmVyeSB2YWx1ZSBiZWxvdyB0aGUgbWVhbiDigJMgbG4gb2YgYSBuZWdhdGl2ZSBudW1iZXIgaXMgTmFOLg==',
                   'missing': 'Y2hlY2sgd2hpY2ggY29sdW1ucyBjb250YWluIG9ubHkgcG9zaXRpdmUgdmFsdWVzOiBNU1JQIChhZnRlciBzY3J1YmJpbmcpLCBQb3B1bGFyaXR5IGFuZCBjaXR5IG1wZyBkby4='},
         'kind': 'set',
         'ok': '349cd68e8f506200',
         'options': 'ABCDE',
         'why': 'TVNSUCwgUG9wdWxhcml0eSBhbmQgY2l0eSBtcGcgYXJlIHN0cmljdGx5IHBvc2l0aXZlLiBDeWxpbmRlcnMgY29udGFpbiAwICjihpIgLWluZiwgdXNlIGxvZzFwKSwgYW5kIHotc2NvcmVzIGFyZSBuZWdhdGl2ZSBmb3IgaGFsZiBvZiB0aGUgdmFsdWVzICjihpIgTmFOKSDigJMgbG9nIHNjYWxpbmcgYmVsb25ncyBCRUZPUkUgdGhlIHotc2NvcmUsIG5vdCBhZnRlci4='},
 '6.P': {'hints': {'5c9f0001897ae588': 'b2xkIGNhcnMgaGF2ZSByYXRoZXIgbG93IE1QRy4gV2hpY2ggY2FycyBoYXZlIE1QRyBhYm92ZSAxMDA/',
                   'ca3187891854566c': 'c3BvcnRzIGNhcnMgaGF2ZSBMT1cgaGlnaHdheSBNUEcg4oCTIHRoZXkgd291bGQgYmUgYXQgdGhlIG90aGVyIGVuZC4gV2hpY2ggY2FycyBoYXZlIE1QRyBhYm92ZSAxMDA/',
                   'f4ecd9342ef07d78': 'cGlja3VwcyBhbmQgdmFucyBoYXZlIGxvdyBNUEcuIFdoaWNoIGNhcnMgaGF2ZSBNUEcgYWJvdmUgMTAwPw=='},
         'kind': 'letter',
         'ok': 'cfa708656830b62a',
         'options': 'ABCD',
         'why': 'QWxsIDY2IGVsZWN0cmljIGNhcnMgKE1QR2UgMTAx4oCTMTExKSBhbmQgb25seSA1IHBldHJvbCBjYXJzIGFyZSBhYm92ZSB6ID0gMy4gQ2xpcHBpbmcgd291bGQgbWFrZSBhbGwgZWxlY3RyaWMgY2FycyBsb29rIHRoZSBzYW1lIOKAkyBhbmQgdGhleSBhcmUgcmVhbCwgaW1wb3J0YW50IHZhbHVlcy4='},
 '7.P': {'hints': {'06700ba4fee51f5f': 'aG93IHdpZGUgaXMgZWFjaCBiaW4/ICgyIDA2NSA5MDIg4oiSIDIgMDAyKSAvIDMg4omIIDY5MCAwMDAgVVNELiBIb3cgbWFueSBjYXJzIGNvc3QgbW9yZSB0aGFuIDY5MCAwMDA/',
                   '1627916ab037c83e': 'dGhhdCBpcyBlcXVhbC1GUkVRVUVOQ1kgYmlubmluZyAocWN1dCkuIEVxdWFsLXdpZHRoIGRpdmlkZXMgdGhlIFJBTkdFIDIgMDAwIOKAkyAyIDA2NSA5MDIgaW50byB0aHJlZSBlcXVhbCBwYXJ0cy4='},
         'kind': 'letter',
         'ok': '5e6df125b75c33b5',
         'options': 'ABC',
         'why': 'RWFjaCBiaW4gaXMgYWJvdXQgNjkwIDAwMCBVU0Qgd2lkZTogMTAgNDQ1IGNhcnMgaW4gdGhlIGZpcnN0LCAwIGluIHRoZSBzZWNvbmQsIDYgaHlwZXJjYXJzIGluIHRoZSB0aGlyZC4gRXF1YWwtd2lkdGggYmlubmluZyBpcyB1c2VsZXNzIGZvciBza2V3ZWQgZGF0YSDigJMgdGhlIHNsaWRlIHNheXMgZXhhY3RseSB0aGlzLg=='},
 '9.C': {'hints': {'3b686268feefd39d': 'aGVpZ2h0IGlzIG5vdCBza2V3ZWQgYW5kIGRvZXMgbm90IHNwYW4gb3JkZXJzIG9mIG1hZ25pdHVkZSDigJMgaXQgaXMgKGNsb3NlIHRvKSBub3JtYWwu',
                   '65ccb37b74bd6bc5': 'cmV2ZW51ZSBpcyBhIHBvd2VyIGxhdywgZmFyIGZyb20gbm9ybWFsIOKAkyBmaXggdGhlIHNoYXBlIGZpcnN0Lg==',
                   '7239f869646ff591': 'dG8gY29tcGFyZSBhY3Jvc3MgZXhhbXMgb2YgZGlmZmVyZW50IGRpZmZpY3VsdHkgeW91IG5lZWQgJ2hvdyBmYXIgZnJvbSB0aGUgY2xhc3MgYXZlcmFnZScg4oCTIHRoYXQgaXMgdGhlIHotc2NvcmUu',
                   '90aabc0ce90d61d3': 'dGhlIHByb2JsZW0gaXMgYSBGRVcgZXh0cmVtZSB2YWx1ZXMgaW4gYW4gb3RoZXJ3aXNlIG5vcm1hbCBidWxrIOKAkyB0aGUgc2xpZGUgY2FwcyB0aGVtLg==',
                   'cae0f52cda1230e0': 'cmV2ZW51ZSBzcGFucyBzZXZlcmFsIG9yZGVycyBvZiBtYWduaXR1ZGUgd2l0aCBhIGZldyBnaWFudHMg4oCTIG1pbi1tYXggd291bGQgc3F1ZWV6ZSBuZWFybHkgZXZlcnlvbmUgdG8gMC4=',
                   'cbb770e2e1366f4a': 'dGhlIHJlbGF0aW9uc2hpcCB3aXRoIHRoZSBudW1iZXIgb2Ygc2hvcHBlcnMgaXMgbm90IGxpbmVhciAoaGlnaCBpbiB0aGUgbWlkZGxlKSDigJMgdGhlIHNsaWRlIGZpbmRzIHRocmVlIHRlbXBlcmF0dXJlIGdyb3Vwcy4=',
                   'd210754a8c34309c': 'dGhlIHJlbGF0aW9uc2hpcCB3aXRoIHRoZSBudW1iZXIgb2Ygc2hvcHBlcnMgaXMgbm90IGxpbmVhciAoaGlnaCBpbiB0aGUgbWlkZGxlKSDigJMgdGhlIHNsaWRlIGZpbmRzIHRocmVlIHRlbXBlcmF0dXJlIGdyb3Vwcy4=',
                   'e00888e0df982751': 'dGhlIGJ1bGsgaXMgbm9ybWFsLCBidXQgdmFsdWVzIHVwIHRvIDUwIHdvdWxkIHN0aWxsIGdldCBodWdlIHotc2NvcmVzIOKAkyB0aGUgc2xpZGUgY2FwcyB0aGVtIGF0IDQuMC4=',
                   'e0547d3c98f23c37': 'aGVpZ2h0IGlzIChjbG9zZSB0bykgbm9ybWFsbHkgZGlzdHJpYnV0ZWQg4oCTIHRoZSBzbGlkZSdzIGV4YW1wbGUgZm9yIHotc2NvcmUu',
                   'ec90cecb5e52e8e0': 'YWdlIGlzIHRoZSBzbGlkZSdzIGV4YW1wbGUgZm9yIExJTkVBUiBzY2FsaW5nOiBzdGFibGUgYm91bmRzIDDigJMxMDAsIGZldyBvdXRsaWVycywgcm91Z2hseSB1bmlmb3JtLg=='},
         'kind': 'seq',
         'n': 6,
         'options': 'LZGCB',
         'pos': ['4802403647daa7b6',
                 '54f8ddbedbb151cd',
                 '182ff92329af7106',
                 '666fe58cc21d573b',
                 '47e742ac675b7843',
                 '4c9a744f170398ce'],
         'why': 'QWdlIOKGkiBsaW5lYXIsIHJldmVudWUg4oaSIGxvZywgaGVpZ2h0IOKGkiB6LXNjb3JlLCByb29tc1BlclBlcnNvbiDihpIgY2xpcHBpbmcsIHRlbXBlcmF0dXJlIGZvciBzaG9wcGVycyDihpIgYmlubmluZywgZXhhbSBzY29yZXMgYWNyb3NzIGV4YW1zIOKGkiB6LXNjb3JlLiBUaGVzZSBhcmUgdGhlIGxlY3R1cmUncyBvd24gZXhhbXBsZXMu'}}


# ---------------------------------------------------------------- helpers

def _norm(x):
    if isinstance(x, (list, tuple, np.ndarray, pd.Series)):
        return "(" + ",".join(_norm(v) for v in list(x)) + ")"
    if isinstance(x, (bool, np.bool_)):
        return str(bool(x))
    if isinstance(x, (int, float, np.integer, np.floating)):
        v = float(x)
        if v != v:
            return "nan"
        return f"{round(v, 3) + 0.0:.3f}"
    return str(x)


def _digest(x):
    return hashlib.sha256(("ex11en|" + _norm(x)).encode("utf-8")).hexdigest()[:16]


def _text(b64):
    return base64.b64decode(b64).decode("utf-8")


def _correct(key, value):
    try:
        return _digest(value) == _EXPECTED[key]
    except Exception:
        return False


def _unsolved(*values):
    if any(v is ... for v in values):
        raise AssertionError("❌ Not solved yet – replace `...` with your code and run the task cell again.")


def _check(condition, error_message, ok_message=None):
    if not condition:
        raise AssertionError("❌ " + error_message)
    if ok_message:
        print(ok_message)


def _safe(test):
    try:
        return bool(test())
    except Exception:
        return False


def _call(f, *args, **kwargs):
    """Calls a student function; turns `...` placeholders and crashes into readable messages."""
    try:
        result = f(*args, **kwargs)
    except Exception as e:
        if "ellipsis" in str(e).lower():
            _unsolved(...)
        raise AssertionError(f"❌ Your function raised an error: {type(e).__name__}: {e}")
    if result is ...:
        _unsolved(...)
    return result


def _counts(binned):
    return [int(v) for v in pd.Series(binned).value_counts(sort=False).tolist()]


# ---------------------------------------------------------------- 🔮 / 🔍 answers

def answer(key, value):
    """Checks your answer to a 🔮 predict / 🔍 choose cell."""
    spec = _ANSWERS[key]
    letters = [c for c in str(value).upper() if c.isalpha()]
    if not letters:
        raise AssertionError("❌ Not answered yet – write your answer between the quotes and run the cell again.")
    bad = sorted(set(c for c in letters if c not in spec["options"]))
    if bad:
        raise AssertionError(f"❌ Use only the letters {', '.join(spec['options'])} (not {', '.join(bad)}).")
    kind = spec["kind"]
    if kind == "letter":
        if len(letters) != 1:
            raise AssertionError("❌ Choose exactly one letter.")
        a = letters[0]
        if _digest(f"{key}|{a}") != spec["ok"]:
            hint = spec["hints"].get(_digest(f"{key}|{a}"))
            raise AssertionError("❌ Not quite." + (" Hint: " + _text(hint) if hint else " Think again."))
    elif kind == "set":
        a = "".join(sorted(set(letters)))
        if _digest(f"{key}|{a}") != spec["ok"]:
            hints = [_text(spec["hints"][_digest(f"{key}|{c}")]) for c in a if _digest(f"{key}|{c}") in spec["hints"]]
            if not hints:
                hints = [_text(spec["hints"]["missing"])]
            raise AssertionError("❌ Not quite.\n   Hint: " + "\n   Hint: ".join(hints))
    else:
        n = spec["n"]
        if len(letters) != n:
            raise AssertionError(f"❌ Write exactly {n} letters – one per item, in order.")
        wrong = [i for i, c in enumerate(letters) if _digest(f"{key}|{i + 1}|{c}") != spec["pos"][i]]
        if wrong:
            msg = f"❌ {n - len(wrong)} of {n} correct. Look again at item(s) {', '.join(str(i + 1) for i in wrong)}."
            hints = [_text(spec["hints"][h]) for h in (_digest(f"{key}|{i + 1}|{letters[i]}") for i in wrong) if h in spec["hints"]]
            if hints:
                msg += "\n   Hint: " + "\n   Hint: ".join(hints)
            raise AssertionError(msg)
    print("✅ Correct! " + _text(spec["why"]))


# ---------------------------------------------------------------- 2. scrubbing

def task_2(n_duplicates, n_price_placeholder, n_out_of_range):
    _unsolved(n_duplicates, n_price_placeholder, n_out_of_range)
    _check(_correct("t2_dup", n_duplicates),
           "a) Count the True values of cars.duplicated() – the duplicate rows, not all copies (keep='first' is the default).")
    _check(_correct("t2_ph", n_price_placeholder),
           "b) Count rows of cars_dd (without duplicates!) where MSRP == 2000.")
    _check(_correct("t2_oor", n_out_of_range),
           "c) Count rows of cars_dd where highway MPG > 150.",
           f"✅ Correct! {n_duplicates} duplicates, {n_price_placeholder} placeholder prices and {n_out_of_range} impossible MPG value. "
           "The electric cars (101–111 MPGe) are not counted – they are real.")


# ---------------------------------------------------------------- 3. linear scaling

def task_3(min_max, hp_mm, hp_pm1):
    _unsolved(hp_pm1)
    test = pd.Series([2.0, 4.0, np.nan, 10.0])
    r01 = _call(min_max, test)
    _check(_safe(lambda: np.allclose(pd.Series(r01).to_numpy(dtype=float), [0, 0.25, np.nan, 1], equal_nan=True)),
           "min_max([2, 4, NaN, 10]) should give [0, 0.25, NaN, 1]. Use (x - x.min()) / (x.max() - x.min()).")
    r11 = _call(min_max, test, -1, 1)
    _check(_safe(lambda: np.allclose(pd.Series(r11).to_numpy(dtype=float), [-1, -0.5, np.nan, 1], equal_nan=True)),
           "min_max([2, 4, NaN, 10], -1, 1) should give [-1, -0.5, NaN, 1]. Multiply by (new_max - new_min) and add new_min.")
    _check(_safe(lambda: _correct("t3_med", pd.Series(hp_mm).median())),
           "hp_mm is not min_max(cars_s['Engine HP']).")
    _check(_safe(lambda: _correct("t3_pm1", pd.Series(hp_pm1).median())) and _safe(lambda: round(float(pd.Series(hp_pm1).min()), 6) == -1.0),
           "hp_pm1 should be min_max(hp, -1, 1).",
           f"✅ Correct! The median car has {pd.Series(hp_mm).median():.3f} on [0, 1] – the long right tail of Engine HP (up to 1001 HP) "
           "pushes the typical car into the lower part of the range.")


# ---------------------------------------------------------------- 4. z-score

def task_4(z_score, hp_z):
    r = _call(z_score, pd.Series([1.0, 2.0, 3.0, np.nan]))
    if _safe(lambda: np.allclose(pd.Series(r).to_numpy(dtype=float)[:3], [-1.2247, 0, 1.2247], atol=1e-3)):
        raise AssertionError("❌ You divided by the population standard deviation (ddof=0, e.g. np.std). "
                             "In this notebook use the pandas x.std() (ddof=1).")
    _check(_safe(lambda: np.allclose(pd.Series(r).to_numpy(dtype=float), [-1, 0, 1, np.nan], equal_nan=True)),
           "z_score([1, 2, 3, NaN]) should give [-1, 0, 1, NaN]. Use (x - x.mean()) / x.std().")
    _check(_safe(lambda: _correct("t4_max", pd.Series(hp_z).max())),
           "hp_z is not z_score(cars_s['Engine HP']).",
           "✅ Correct! Mean 0 and standard deviation 1 – check this every time you compute z-scores.")


# ---------------------------------------------------------------- 5. log scaling

def task_5(msrp_log, n_inf, cyl_log):
    _unsolved(msrp_log, n_inf, cyl_log)
    _check(_safe(lambda: _correct("t5_skew", pd.Series(msrp_log).skew())) and _safe(lambda: _correct("t5_med", pd.Series(msrp_log).median())),
           "a) msrp_log should be np.log(cars_s['MSRP']) – the natural logarithm (not log10, not log1p).")
    _check(_correct("t5_inf", n_inf),
           "b) Take np.log(cars_s['Engine Cylinders']) and count np.isinf(...) – sum the True values.")
    s = pd.Series(cyl_log)
    _check(_safe(lambda: not np.isinf(s).any()) and _safe(lambda: _correct("t5_cyl", s.max())),
           "c) Use np.log1p(cars_s['Engine Cylinders']) – ln(1 + x) works with 0.",
           f"✅ Correct! {n_inf} electric cars have 0 cylinders: np.log gives -inf, np.log1p gives 0. "
           "Remember: log1p changes the meaning a little (ln(1 + x), not ln(x)) – say so in the homework if you use it.")


# ---------------------------------------------------------------- 6. clipping

def task_6(hp_z_clip, n_clipped):
    _unsolved(hp_z_clip, n_clipped)
    s = pd.Series(hp_z_clip)
    _check(_safe(lambda: round(float(s.max()), 6) == 3.0),
           "a) The largest value of hp_z_clip should be exactly 3 – use z_hp.clip(-3, 3).")
    _check(_safe(lambda: _correct("t6_min", s.min())) and _safe(lambda: _correct("t6_n_left", int(s.notna().sum()))),
           "a) Only values outside [-3, 3] may change, and no row may disappear – clip, don't filter.")
    _check(_correct("t6_n", n_clipped),
           "b) Count the values of z_hp with an absolute value above 3: (z_hp.abs() > 3).sum().",
           f"✅ Correct! {n_clipped} cars (all above +3, none below −3) now share the value 3.0 – the 'hill' on the right of the clipped histogram.")


# ---------------------------------------------------------------- 7. binning

def task_7(msrp_width, msrp_freq, msrp_custom):
    _unsolved(msrp_width, msrp_freq, msrp_custom)
    _check(_safe(lambda: _correct("t7_width", _counts(msrp_width))),
           "a) Use pd.cut(msrp, 3).")
    _check(_safe(lambda: list(pd.Series(msrp_freq).cat.categories) == ["low", "mid", "high"]),
           "b) Use pd.qcut(msrp, 3, labels=['low', 'mid', 'high']).")
    _check(_safe(lambda: _correct("t7_freq", _counts(msrp_freq))),
           "b) The counts are not equal-frequency – use pd.qcut, not pd.cut.")
    _check(_safe(lambda: list(pd.Series(msrp_custom).cat.categories) == ["budget", "mid", "premium"]),
           "c) Use the labels 'budget', 'mid', 'premium' and the edges [0, 25000, 50000, np.inf].")
    if _safe(lambda: _correct("t7_custom_right", _counts(msrp_custom))):
        raise AssertionError("❌ c) Almost – but with the default right=True the bins are (0, 25000], (25000, 50000], … "
                             "so a car at exactly 25 000 is 'budget'. The task says 'under 25 000' → right=False.")
    _check(_safe(lambda: _correct("t7_custom", _counts(msrp_custom))),
           "c) Use pd.cut(msrp, [0, 25000, 50000, np.inf], labels=[...], right=False).",
           "✅ Correct! Equal-width is useless here (one bin is empty), equal-frequency gives thirds, "
           "and the custom bins mean something but have uneven sizes.")
