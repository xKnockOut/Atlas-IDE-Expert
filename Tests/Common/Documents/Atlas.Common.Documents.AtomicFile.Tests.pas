unit Atlas.Common.Documents.AtomicFile.Tests;

// Tests von TAtomicFile: Schreiben über eine Nachbardatei, die alte Fassung bleibt bei jedem Fehler erhalten,
// keine Reste; SaveToFile von TFileEncoding geht denselben Weg.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtomicFileTests = class
  private
    FFolder: string;
    /// <summary>Datei AName im Testordner.</summary>
    function PathOf(const AName: string): string;
    /// <summary>Anzahl der Dateien im Testordner.</summary>
    function FileCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Vorhandene Datei bekommt die neuen Bytes, keine Nachbardatei bleibt liegen.</summary>
    [Test]
    procedure WriteBytesReplacesContent;
    /// <summary>Fehlende Datei wird angelegt.</summary>
    [Test]
    procedure WriteBytesCreatesMissingFile;
    /// <summary>Scheitert das Ersetzen, bleibt die alte Datei unverändert, die Nachbardatei verschwindet und die
    /// Meldung nennt keinen Pfad.</summary>
    [Test]
    procedure FailedReplaceKeepsOriginalAndRemovesTemporary;
    /// <summary>TryWriteBytes meldet das Scheitern ohne Ausnahme mit Grund.</summary>
    [Test]
    procedure TryWriteBytesReportsFailure;
    /// <summary>Lässt sich schon die Nachbardatei nicht anlegen (Ordner fehlt), meldet TryWriteBytes das.</summary>
    [Test]
    procedure MissingFolderIsReported;
    /// <summary>Ohne Replacer ersetzt Replace ein vorhandenes Ziel; fehlt die Quelle, False.</summary>
    [Test]
    procedure ReplaceWithoutPlatformOverwritesTarget;
    /// <summary>Replacer der Plattform wird benutzt.</summary>
    [Test]
    procedure UsesPlatformReplacer;
    /// <summary>WriteText schreibt die Präambel der Kodierung wie TFile.WriteAllText.</summary>
    [Test]
    procedure WriteTextWritesPreamble;
    /// <summary>SaveToFile erhält Kodierung und Zeilenenden und schreibt über den atomaren Weg.</summary>
    [Test]
    procedure SaveToFileKeepsEncodingAndLineBreaks;
    /// <summary>Scheitert das Ersetzen in SaveToFile, bleibt die Quelldatei unverändert (früher: abgeschnitten).
    /// </summary>
    [Test]
    procedure SaveToFileFailureKeepsOriginal;
  end;

implementation

uses
  // Winapi.Windows: Delphi expandiert RenameFile nur damit (H2443).
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Documents.FileEncoding;

function RefusingReplacer: TFileReplacer;
begin
  Result :=
    function(const ASource, ATarget: string): Boolean
    begin
      Result := False;
    end;
end;

{ TAtomicFileTests }

procedure TAtomicFileTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath,
    'AtlasAtomicFile' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder);
  TAtomicFile.Replacer := nil;
end;

procedure TAtomicFileTests.TearDown;
begin
  TAtomicFile.Replacer := nil;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TAtomicFileTests.PathOf(const AName: string): string;
begin
  Result := FFolder + AName;
end;

function TAtomicFileTests.FileCount: Integer;
begin
  Result := Length(TDirectory.GetFiles(FFolder));
end;

procedure TAtomicFileTests.WriteBytesReplacesContent;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
end;

procedure TAtomicFileTests.WriteBytesCreatesMissingFile;
begin
  TAtomicFile.WriteBytes(PathOf('neu.pas'), TEncoding.ASCII.GetBytes('x'));
  Assert.AreEqual('x', TFile.ReadAllText(PathOf('neu.pas'), TEncoding.ASCII));
  Assert.AreEqual(1, FileCount);
end;

procedure TAtomicFileTests.FailedReplaceKeepsOriginalAndRemovesTemporary;
var
  mMessage: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  TAtomicFile.Replacer := RefusingReplacer();
  mMessage := '';
  try
    TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  except
    on E: EAtomicFileError do
      mMessage := E.Message;
  end;
  Assert.AreNotEqual('', mMessage, 'EAtomicFileError');
  Assert.IsFalse(mMessage.Contains(FFolder), 'ohne Pfad');
  Assert.AreEqual('alt', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII), 'alte Fassung');
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
end;

procedure TAtomicFileTests.TryWriteBytesReportsFailure;
var
  mError: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  TAtomicFile.Replacer := RefusingReplacer();
  Assert.IsFalse(TAtomicFile.TryWriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'), mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual('alt', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  mError := '';
end;

procedure TAtomicFileTests.MissingFolderIsReported;
var
  mError: string;
begin
  Assert.IsFalse(TAtomicFile.TryWriteBytes(PathOf('fehlt' + PathDelim + 'a.pas'), TEncoding.ASCII.GetBytes('x'),
    mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(mError.Contains(FFolder), 'ohne Pfad');
  mError := '';
end;

procedure TAtomicFileTests.ReplaceWithoutPlatformOverwritesTarget;
begin
  TFile.WriteAllText(PathOf('neu.txt'), 'neu', TEncoding.ASCII);
  TFile.WriteAllText(PathOf('alt.txt'), 'alt', TEncoding.ASCII);
  Assert.IsTrue(TAtomicFile.Replace(PathOf('neu.txt'), PathOf('alt.txt')), 'ersetzt');
  Assert.IsFalse(TFile.Exists(PathOf('neu.txt')), 'Quelle weg');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('alt.txt'), TEncoding.ASCII));
  Assert.IsFalse(TAtomicFile.Replace(PathOf('neu.txt'), PathOf('alt.txt')), 'fehlende Quelle');
  Assert.AreEqual(1, FileCount, 'keine Sicherungsdatei');
end;

procedure TAtomicFileTests.UsesPlatformReplacer;
var
  mCalls: Integer;
begin
  mCalls := 0;
  TAtomicFile.Replacer :=
    function(const ASource, ATarget: string): Boolean
    begin
      Inc(mCalls);
      Result := RenameFile(ASource, ATarget);
    end;
  TAtomicFile.WriteBytes(PathOf('neu.pas'), TEncoding.ASCII.GetBytes('x'));
  Assert.AreEqual(1, mCalls);
  Assert.AreEqual('x', TFile.ReadAllText(PathOf('neu.pas'), TEncoding.ASCII));
end;

procedure TAtomicFileTests.WriteTextWritesPreamble;
var
  mBytes: TBytes;
begin
  TAtomicFile.WriteText(PathOf('a.json'), '{}', TEncoding.UTF8);
  mBytes := TFile.ReadAllBytes(PathOf('a.json'));
  Assert.AreEqual(5, Integer(Length(mBytes)));
  Assert.AreEqual(Integer($EF), Integer(mBytes[0]));
  Assert.AreEqual(Integer(Ord('}')), Integer(mBytes[4]));
end;

procedure TAtomicFileTests.SaveToFileKeepsEncodingAndLineBreaks;
var
  mFormat: TFileFormat;
  mBytes: TBytes;
begin
  mFormat := Default(TFileFormat);
  mFormat.Encoding := TFileEncodingKind.Utf8Bom;
  mFormat.LineBreak := TLineBreakStyle.CRLF;
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  TFileEncoding.SaveToFile(PathOf('a.pas'), 'unit A;'#10'end.', mFormat);
  mBytes := TFile.ReadAllBytes(PathOf('a.pas'));
  Assert.AreEqual(#$FEFF'unit A;'#13#10'end.', TEncoding.UTF8.GetString(mBytes));
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
end;

procedure TAtomicFileTests.SaveToFileFailureKeepsOriginal;
var
  mFormat: TFileFormat;
begin
  mFormat := Default(TFileFormat);
  TFile.WriteAllText(PathOf('a.pas'), 'unit Alt;', TEncoding.ASCII);
  TAtomicFile.Replacer := RefusingReplacer();
  Assert.WillRaise(
    procedure
    begin
      TFileEncoding.SaveToFile(PathOf('a.pas'), 'unit Neu;', mFormat);
    end, EAtomicFileError);
  Assert.AreEqual('unit Alt;', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
end;

end.
