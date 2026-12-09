unit Atlas.Common.Documents.AtomicFile.Tests;

// Tests von TAtomicFile: Schreiben über eine Nachbardatei, die alte Fassung bleibt bei jedem Fehler erhalten,
// keine Reste; SaveToFile von TFileEncoding geht denselben Weg. Eine Verknüpfung bleibt Verknüpfung (geschrieben
// wird ihr Ziel), und was die Plattform über das Ziel meldet (schreibgeschützt, weitere Namen), bestimmt den Weg.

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
    /// <summary>Legt Unterordner ATargetFolder mit der Datei a.pas (Inhalt 'alt') und im Testordner die
    /// Verknüpfung ALinkName darauf an; False, wenn das System hier keine Verknüpfungen anlegen lässt (Windows
    /// ohne Entwicklermodus).</summary>
    function LinkTo(const ATargetFolder, ALinkName: string): Boolean;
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
    /// <summary>Schreiben über eine Verknüpfung: Die Verknüpfung bleibt, ihr Ziel hat den neuen Inhalt, und
    /// weder neben der Verknüpfung noch neben dem Ziel bleibt eine Nachbardatei.</summary>
    [Test]
    procedure WritingThroughSymlinkKeepsTheLink;
    /// <summary>Auch über zwei Verknüpfungen hintereinander und eine relative Verknüpfung.</summary>
    [Test]
    procedure WritingThroughChainedRelativeSymlinks;
    /// <summary>SaveToFile über eine Verknüpfung (--fix auf eine eingebundene Unit).</summary>
    [Test]
    procedure SaveToFileThroughSymlinkKeepsTheLink;
    /// <summary>Der Bewahrer bekommt die fertige Nachbardatei und das vorhandene Ziel, bevor ersetzt wird.</summary>
    [Test]
    procedure KeeperSeesTemporaryAndTarget;
    /// <summary>Ohne vorhandenes Ziel wird der Bewahrer nicht gefragt.</summary>
    [Test]
    procedure KeeperIsNotAskedForNewFile;
    /// <summary>Meldet die Plattform das Ziel als schreibgeschützt, scheitert das Schreiben; das Ziel bleibt
    /// unverändert, keine Nachbardatei.</summary>
    [Test]
    procedure ReadOnlyTargetIsNotReplaced;
    /// <summary>Hat das Ziel weitere Namen (Hardlinks), wird an Ort und Stelle geschrieben statt ersetzt: Ein
    /// kürzerer Inhalt kürzt die Datei, der Ersetzer wird nicht gerufen, keine Nachbardatei.</summary>
    [Test]
    procedure LinkedTargetIsWrittenInPlace;
    /// <summary>Nach dem Schreiben verschwinden alte Reste abgebrochener Schreiber aus dem Ordner; frische bleiben.
    /// </summary>
    [Test]
    procedure WritingRemovesOldLeftovers;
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
  TAtomicFile.Keeper := nil;
end;

procedure TAtomicFileTests.TearDown;
begin
  TAtomicFile.Replacer := nil;
  TAtomicFile.Keeper := nil;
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

function TAtomicFileTests.LinkTo(const ATargetFolder, ALinkName: string): Boolean;
var
  mTarget: string;
begin
  ForceDirectories(PathOf(ATargetFolder));
  mTarget := PathOf(ATargetFolder + PathDelim + 'a.pas');
  TFile.WriteAllText(mTarget, 'alt', TEncoding.ASCII);
  Result := FileCreateSymLink(PathOf(ALinkName), mTarget);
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

procedure TAtomicFileTests.WritingThroughSymlinkKeepsTheLink;
var
  mTarget: string;
begin
  if not LinkTo('echt', 'a.pas') then
  begin
    // Ohne das Recht, Verknüpfungen anzulegen, gibt es hier nichts zu prüfen.
    Assert.IsFalse(TFile.Exists(PathOf('a.pas')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  mTarget := '';
  Assert.IsTrue(FileGetSymLinkTarget(PathOf('a.pas'), mTarget), 'bleibt eine Verknüpfung');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('echt' + PathDelim + 'a.pas'), TEncoding.ASCII), 'Ziel');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII), 'über die Verknüpfung gelesen');
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei neben der Verknüpfung');
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(PathOf('echt')))), 'keine Nachbardatei neben dem Ziel');
  mTarget := '';
end;

procedure TAtomicFileTests.WritingThroughChainedRelativeSymlinks;
var
  mTarget: string;
begin
  // b.pas -> a.pas (relativ) -> echt/a.pas
  if not LinkTo('echt', 'a.pas') or not FileCreateSymLink(PathOf('b.pas'), 'a.pas') then
  begin
    Assert.IsFalse(TFile.Exists(PathOf('b.pas')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  TAtomicFile.WriteBytes(PathOf('b.pas'), TEncoding.ASCII.GetBytes('neu'));
  mTarget := '';
  Assert.IsTrue(FileGetSymLinkTarget(PathOf('b.pas'), mTarget), 'b bleibt eine Verknüpfung');
  Assert.IsTrue(FileGetSymLinkTarget(PathOf('a.pas'), mTarget), 'a bleibt eine Verknüpfung');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('echt' + PathDelim + 'a.pas'), TEncoding.ASCII), 'Ziel');
  Assert.AreEqual(2, FileCount, 'nur die beiden Verknüpfungen');
  mTarget := '';
end;

procedure TAtomicFileTests.SaveToFileThroughSymlinkKeepsTheLink;
var
  mTarget: string;
begin
  if not LinkTo('echt', 'a.pas') then
  begin
    Assert.IsFalse(TFile.Exists(PathOf('a.pas')), 'keine Verknüpfung angelegt');
    Exit;
  end;
  TFileEncoding.SaveToFile(PathOf('a.pas'), 'unit A;', Default(TFileFormat));
  mTarget := '';
  Assert.IsTrue(FileGetSymLinkTarget(PathOf('a.pas'), mTarget), 'bleibt eine Verknüpfung');
  Assert.AreEqual('unit A;', TFile.ReadAllText(PathOf('echt' + PathDelim + 'a.pas'), TEncoding.ASCII));
  mTarget := '';
end;

procedure TAtomicFileTests.KeeperSeesTemporaryAndTarget;
var
  mCalls: Integer;
  mSourceThere, mTargetOld: Boolean;
  mTarget: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  mCalls := 0;
  mSourceThere := False;
  mTargetOld := False;
  mTarget := '';
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Inc(mCalls);
      mTarget := ATarget;
      mSourceThere := TFile.ReadAllText(ASource, TEncoding.ASCII) = 'neu';
      mTargetOld := TFile.ReadAllText(ATarget, TEncoding.ASCII) = 'alt';
      Result := TAtomicTargetKind.Replaceable;
    end;
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual(1, mCalls);
  Assert.AreEqual(PathOf('a.pas'), mTarget);
  Assert.IsTrue(mSourceThere, 'Nachbardatei ist fertig geschrieben');
  Assert.IsTrue(mTargetOld, 'Ziel ist noch das alte');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  mTarget := '';
end;

procedure TAtomicFileTests.KeeperIsNotAskedForNewFile;
var
  mCalls: Integer;
begin
  mCalls := 0;
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Inc(mCalls);
      Result := TAtomicTargetKind.ReadOnly;
    end;
  TAtomicFile.WriteBytes(PathOf('neu.pas'), TEncoding.ASCII.GetBytes('x'));
  Assert.AreEqual(0, mCalls);
  Assert.AreEqual('x', TFile.ReadAllText(PathOf('neu.pas'), TEncoding.ASCII));
end;

procedure TAtomicFileTests.ReadOnlyTargetIsNotReplaced;
var
  mError: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Result := TAtomicTargetKind.ReadOnly;
    end;
  Assert.IsFalse(TAtomicFile.TryWriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'), mError));
  Assert.AreNotEqual('', mError);
  Assert.IsFalse(mError.Contains(FFolder), 'ohne Pfad');
  Assert.AreEqual('alt', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII), 'unverändert');
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
  mError := '';
end;

procedure TAtomicFileTests.LinkedTargetIsWrittenInPlace;
var
  mReplaced: Integer;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'ein langer alter Inhalt', TEncoding.ASCII);
  mReplaced := 0;
  TAtomicFile.Replacer :=
    function(const ASource, ATarget: string): Boolean
    begin
      Inc(mReplaced);
      Result := False;
    end;
  TAtomicFile.Keeper :=
    function(const ASource, ATarget: string): TAtomicTargetKind
    begin
      Result := TAtomicTargetKind.Linked;
    end;
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual(0, mReplaced, 'nicht ersetzt');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII), 'gekürzt und neu');
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei, auch keine *.atlas-recover');
end;

procedure TAtomicFileTests.WritingRemovesOldLeftovers;
const
  cThreeHours = 3 / 24;
begin
  TFile.WriteAllText(PathOf('b.pas.4711.atlas-tmp'), 'Rest', TEncoding.ASCII);
  TFile.WriteAllText(PathOf('b.pas.4711.atlas-bak'), 'Rest', TEncoding.ASCII);
  TFile.WriteAllText(PathOf('c.pas.4712.atlas-tmp'), 'frisch', TEncoding.ASCII);
  FileSetDate(PathOf('b.pas.4711.atlas-tmp'), DateTimeToFileDate(Now - cThreeHours));
  FileSetDate(PathOf('b.pas.4711.atlas-bak'), DateTimeToFileDate(Now - cThreeHours));
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('x'));
  Assert.IsFalse(TFile.Exists(PathOf('b.pas.4711.atlas-tmp')), 'alter Rest');
  Assert.IsFalse(TFile.Exists(PathOf('b.pas.4711.atlas-bak')), 'alte Sicherung');
  Assert.IsTrue(TFile.Exists(PathOf('c.pas.4712.atlas-tmp')), 'ein laufender Schreiber bleibt unberührt');
  Assert.AreEqual(2, FileCount);
end;

end.
