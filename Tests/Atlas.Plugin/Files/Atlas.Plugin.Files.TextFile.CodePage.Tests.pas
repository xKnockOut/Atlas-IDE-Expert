unit Atlas.Plugin.Files.TextFile.CodePage.Tests;

// Speichern in einer ANSI-Codepage, die den Text nicht darstellen kann. Eigene Unit, weil die übrigen Tests von
// Atlas.Plugin.Files.TextFile Windows brauchen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasTextFileCodePageTests = class
  public
    /// <summary>Zeichen, die es in der ANSI-Codepage der Datei nicht gibt: Save lehnt ab, die Datei bleibt
    /// (#4550).</summary>
    [Test]
    procedure RefusesTextOutsideAnsiCodePage;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.TextFile;

function Hex(const ABytes: TBytes): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in ABytes do
  begin
    Result := Result + IntToHex(mByte, 2);
  end;
end;

{ TAtlasTextFileCodePageTests }

procedure TAtlasTextFileCodePageTests.RefusesTextOutsideAnsiCodePage;
var
  mFileName: string;
  mSource: TBytes;
  mContent: TAtlasTextFileContent;
begin
  mFileName := TPath.GetTempFileName;
  mSource := TBytes.Create($E4, $0D, $0A);
  TFile.WriteAllBytes(mFileName, mSource);
  try
    mContent := TAtlasTextFile.Load(mFileName, 1252);
    mContent.Text := mContent.Text + #$4E2D;
    Assert.WillRaise(
      procedure
      begin
        TAtlasTextFile.Save(mFileName, mContent);
      end, EAtlasTextFileError);
    Assert.AreEqual(Hex(mSource), Hex(TFile.ReadAllBytes(mFileName)));
    // Was die Codepage kennt, geht weiter; UTF-8 kennt alles.
    mContent.Text := #$00E4#$20AC;
    TAtlasTextFile.Save(mFileName, mContent);
    Assert.AreEqual(Hex(TBytes.Create($E4, $80)), Hex(TFile.ReadAllBytes(mFileName)));
    mContent.Encoding := TAtlasTextEncoding.Utf8;
    mContent.Text := #$4E2D;
    TAtlasTextFile.Save(mFileName, mContent);
    Assert.AreEqual(3, Integer(Length(TFile.ReadAllBytes(mFileName))));
  finally
    TFile.Delete(mFileName);
  end;
end;

end.
