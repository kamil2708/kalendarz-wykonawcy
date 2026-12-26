import base64
import binascii
import os
import sys
from pathlib import Path

OUT_PATH = Path("android/app/release.jks")


def main() -> None:
    raw = os.environ.get("ANDROID_KEYSTORE_BASE64", "")
    # Usuń spacje, znaki tabulacji, CR/LF i ewentualny BOM UTF-8 z PowerShella
    cleaned = "".join(raw.lstrip("\ufeff").split())
    if not cleaned:
        print("::error::Sekret ANDROID_KEYSTORE_BASE64 jest pusty.")
        sys.exit(1)

    # Uzupełnij brakujący padding '=' jeśli został ucięty przy kopiowaniu
    padding = (-len(cleaned)) % 4
    if padding:
        cleaned += "=" * padding

    try:
        data = base64.b64decode(cleaned, validate=True)
    except (binascii.Error, ValueError) as exc:
        print(
            f"::error::ANDROID_KEYSTORE_BASE64 nie jest poprawnym ciągiem Base64 "
            f"(długość po oczyszczeniu: {len(cleaned)} znaków, błąd: {exc}). "
            f"Uruchom ponownie w PowerShell: "
            f'[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\\Users\\Kamil\\upload-keystore.jks")) | Set-Clipboard'
        )
        sys.exit(1)

    # Sprawdź nagłówek JKS (0xFEEDFEED) lub PKCS12 (0x30)
    if len(data) < 32 or not (data[:4] == b"\xfe\xed\xfe\xed" or data[0:1] == b"\x30"):
        print(
            f"::error::Zdekodowany plik nie wygląda jak prawidłowy keystore JKS/PKCS12 "
            f"(rozmiar: {len(data)} bajtów). Upewnij się, że wkleiłeś Base64 pliku upload-keystore.jks."
        )
        sys.exit(1)

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_bytes(data)
    print(f"Zdekodowano stały keystore release ({len(data)} bajtów) -> {OUT_PATH}")


if __name__ == "__main__":
    main()
