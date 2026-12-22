/// <summary>ZIP-Artefakte für die Tests der CI-Anbieter (#1435).</summary>
unit Atlas.Tests.CiArchive;

// ZIP-Artefakte mit Testberichten für die Tests der CI-Anbieter (#1435), im Speicher gebaut.

interface

uses
  System.SysUtils;

type
  /// <summary>Baut Archive im Speicher.</summary>
  TTestCiArchive = record
  public const
    /// <summary>JUnit-Bericht mit je einem erfolgreichen, fehlgeschlagenen, abgebrochenen und übersprungenen Test.
    /// </summary>
    cJUnit = '<?xml version="1.0"?><testsuites><testsuite name="Kasse">' +
      '<testcase classname="Kasse.Tests.TRechner" name="Teilen"/>' +
      '<testcase classname="Kasse.Tests.TRechner" name="Summe"><failure message="Erwartet 3, erhalten 2"/></testcase>' +
      '<testcase classname="Kasse.Tests.TRechner" name="Laden"><error message="EFOpenError"/></testcase>' +
      '<testcase classname="Kasse.Tests.TRechner" name="Drucken"><skipped/></testcase></testsuite></testsuites>';
  public
    /// <summary>Archiv mit den Dateien ANames und ihren Inhalten ATexts (UTF-8, gleich viele).</summary>
    class function Zip(const ANames, ATexts: array of string): TBytes; static;
  end;

implementation

uses
  System.Classes,
  System.Zip;

class function TTestCiArchive.Zip(const ANames, ATexts: array of string): TBytes;
var
  mZip: TZipFile;
  mStream: TBytesStream;
  mIndex: Integer;
begin
  mStream := TBytesStream.Create;
  try
    mZip := TZipFile.Create;
    try
      mZip.Open(mStream, zmWrite);
      for mIndex := 0 to High(ANames) do
      begin
        mZip.Add(TEncoding.UTF8.GetBytes(ATexts[mIndex]), ANames[mIndex]);
      end;
      mZip.Close;
    finally
      mZip.Free;
    end;
    Result := Copy(mStream.Bytes, 0, mStream.Size);
  finally
    mStream.Free;
  end;
end;

end.
