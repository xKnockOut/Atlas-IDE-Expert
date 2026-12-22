unit Atlas.IDE.VersionControl.LocalHistory.Restore.Tests;

// Rücknahme aus dem lokalen Verlauf (#4005): Der geplante Workspace-Edit stellt den Text eines Stands her, Kodierung
// und Zeilenenden bleiben, eine gelöschte Datei entsteht in ihrer alten Kodierung neu. Was nicht geht, steht in
// Skipped.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryRestorePlanTests = class
  private
    FFolder: TLocalHistoryFolder;
    FBuffers: TArray<TAtlasLocalHistoryBuffer>;
    FRestore: TAtlasLocalHistoryRestore;
    /// <summary>Speichert AName zur Minute AMinute mit den Bytes ABytes; liefert die Kennung des Stands.</summary>
    function SaveBytes(const AName: string; const ABytes: TBytes; AMinute: Integer): Integer;
    /// <summary>Wie SaveBytes mit dem Text AText als UTF-8 ohne BOM.</summary>
    function Save(const AName, AText: string; AMinute: Integer): Integer;
    /// <summary>Offener Puffer von AName.</summary>
    procedure AddBuffer(const AName, AText: string);
    /// <summary>Plant die Rücknahme auf den Stand AEntryId nach FRestore; AName = '' für alle Dateien.</summary>
    procedure Plan(AEntryId: Integer; const AName: string = '');
    /// <summary>Bytes der Datei AName, nachdem FRestore auf der Platte angewendet ist.</summary>
    function Restored(const AName: string): TBytes;
    /// <summary>Text der Datei AName in FRestore: Änderungen angewendet auf die Grundlage.</summary>
    function RestoredText(const AName: string): string;
    /// <summary>Ausgelassene Dateien als „Name=Grund“, mit Komma getrennt.</summary>
    function Skipped: string;
    /// <summary>Dateien von FRestore.Bases, mit Komma getrennt.</summary>
    function Touched: string;
    /// <summary>Bytes als Hexadezimalzahl, für lesbare Meldungen.</summary>
    class function Hex(const ABytes: TBytes): string; static;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TextComesBack;
    [Test]
    procedure AnsiFileKeepsItsEncoding;
    [Test]
    procedure Utf8WithoutBomStays;
    [Test]
    procedure BomOfNowStays;
    [Test]
    procedure LineBreaksOfNowStay;
    [Test]
    procedure EmptiedFileGetsItsLineBreaks;
    [Test]
    procedure MixedLineBreaksComeBack;
    [Test]
    procedure DeletedFileComesBack;
    [Test]
    procedure DeletedEmptyFileComesBack;
    [Test]
    procedure UnsavedBufferIsTheBase;
    [Test]
    procedure FileChangedOutsideIsTheBase;
    [Test]
    procedure OnlyTheFileOfTheRequest;
    [Test]
    procedure AllFilesOfTheHistory;
    [Test]
    procedure EqualFilesStayOut;
    [Test]
    procedure NewAndUnknownFilesAreSkipped;
    [Test]
    procedure UnreadableContentIsSkipped;
    [Test]
    procedure FileOnlyInTheEditorIsSkipped;
    [Test]
    procedure LostCharactersAreSkipped;
    [Test]
    procedure EntryGoneMeansNothingToDo;
    [Test]
    procedure OneFileOpensInTheEditor;
    [Test]
    procedure SeveralFilesFollowTheSetting;
    [Test]
    procedure WithoutJournalEverythingOpens;
  end;

implementation

uses
  System.IOUtils,
  System.TypInfo,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Restore;

const
  /// <summary>„grün“ und Zeilenumbruch in Windows-1252.</summary>
  cGreenAnsi: array[0..5] of Byte = ($67, $72, $FC, $6E, $0D, $0A);
  /// <summary>„rot“ und Zeilenumbruch.</summary>
  cRedAnsi: array[0..4] of Byte = ($72, $6F, $74, $0D, $0A);

/// <summary>ABytes als dynamisches Array.</summary>
function BytesOf(const ABytes: array of Byte): TBytes;
var
  mAt: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ABytes));
  for mAt := 0 to High(ABytes) do
  begin
    Result[mAt] := ABytes[mAt];
  end;
end;

{ TAtlasLocalHistoryRestorePlanTests }

procedure TAtlasLocalHistoryRestorePlanTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
end;

procedure TAtlasLocalHistoryRestorePlanTests.TearDown;
begin
  FBuffers := nil;
  FRestore := Default(TAtlasLocalHistoryRestore);
  FreeAndNil(FFolder);
end;

function TAtlasLocalHistoryRestorePlanTests.SaveBytes(const AName: string; const ABytes: TBytes;
  AMinute: Integer): Integer;
var
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  FFolder.WriteBytes(AName, ABytes, AMinute);
  FFolder.Minute := AMinute;
  mOutcome := FFolder.Saved(AName);
  Assert.AreEqual('', mOutcome.Error);
  Result := mOutcome.EntryId;
end;

function TAtlasLocalHistoryRestorePlanTests.Save(const AName, AText: string; AMinute: Integer): Integer;
begin
  Result := SaveBytes(AName, TEncoding.UTF8.GetBytes(AText), AMinute);
end;

procedure TAtlasLocalHistoryRestorePlanTests.AddBuffer(const AName, AText: string);
var
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  mBuffer.FileName := FFolder.PathOf(AName);
  mBuffer.Text := AText;
  FBuffers := FBuffers + [mBuffer];
end;

procedure TAtlasLocalHistoryRestorePlanTests.Plan(AEntryId: Integer; const AName: string);
var
  mRequest: TAtlasLocalHistoryRestoreRequest;
begin
  mRequest := Default(TAtlasLocalHistoryRestoreRequest);
  mRequest.EntryId := AEntryId;
  mRequest.Buffers := FBuffers;
  if AName <> '' then
  begin
    mRequest.FileName := FFolder.PathOf(AName);
  end;
  FRestore := TAtlasLocalHistoryRestorePlan.Restore(FFolder.History, mRequest);
end;

function TAtlasLocalHistoryRestorePlanTests.RestoredText(const AName: string): string;
var
  mBase: TAtlasLocalHistoryBase;
  mFile: TLspFileEdits;
begin
  Result := 'keine Grundlage';
  for mBase in FRestore.Bases do
  begin
    if mBase.FileName = FFolder.PathOf(AName) then
    begin
      Result := mBase.Text;
    end;
  end;
  for mFile in FRestore.Edit.Files do
  begin
    if mFile.FileName = FFolder.PathOf(AName) then
    begin
      Result := TLspEdits.Apply(Result, mFile.Edits);
    end;
  end;
end;

function TAtlasLocalHistoryRestorePlanTests.Restored(const AName: string): TBytes;
var
  mContent: TAtlasTextFileContent;
  mOperation: TLspFileOperation;
begin
  if TFile.Exists(FFolder.PathOf(AName)) then
  begin
    mContent := TAtlasTextFile.Load(FFolder.PathOf(AName), 0);
  end
  else
  begin
    mContent := Default(TAtlasTextFileContent);
    for mOperation in FRestore.Edit.Operations do
    begin
      Assert.IsTrue(mOperation.HasEncoding);
      Assert.AreEqual<TLspFileOperationKind>(TLspFileOperationKind.Create, mOperation.Kind);
      Assert.AreEqual(FFolder.PathOf(AName), mOperation.FileName);
      mContent := mOperation.Encoding;
    end;
  end;
  mContent.Text := RestoredText(AName);
  Result := TAtlasTextFile.Encode(mContent);
end;

function TAtlasLocalHistoryRestorePlanTests.Skipped: string;
var
  mSkipped: TAtlasLocalHistorySkipped;
begin
  Result := '';
  for mSkipped in FRestore.Skipped do
  begin
    Result := Result + Format(',%s=%s', [mSkipped.Relative,
      GetEnumName(TypeInfo(TAtlasLocalHistorySkip), Ord(mSkipped.Reason))]);
    Assert.AreEqual(FFolder.PathOf(mSkipped.Relative), mSkipped.FileName);
    Assert.AreEqual(mSkipped.Reason = TAtlasLocalHistorySkip.Unreadable, mSkipped.Error <> '');
  end;
  Result := Result.Substring(1);
end;

function TAtlasLocalHistoryRestorePlanTests.Touched: string;
var
  mBase: TAtlasLocalHistoryBase;
begin
  Result := '';
  for mBase in FRestore.Bases do
  begin
    Result := Result + ',' + ExtractFileName(mBase.FileName);
  end;
  Result := Result.Substring(1);
end;

class function TAtlasLocalHistoryRestorePlanTests.Hex(const ABytes: TBytes): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in ABytes do
  begin
    Result := Result + IntToHex(mByte, 2);
  end;
end;

procedure TAtlasLocalHistoryRestorePlanTests.TextComesBack;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10'zwei'#13#10, 1);
  Save('A.pas', 'eins'#13#10'drei'#13#10'vier'#13#10, 2);
  Plan(mFirst);
  Assert.AreEqual(mFirst, FRestore.Entry.Id);
  Assert.AreEqual('A.pas', Touched);
  Assert.AreEqual('eins'#13#10'zwei'#13#10, RestoredText('A.pas'));
  Assert.AreEqual(0, Integer(Length(FRestore.Edit.Operations)));
end;

procedure TAtlasLocalHistoryRestorePlanTests.AnsiFileKeepsItsEncoding;
var
  mFirst: Integer;
begin
  FFolder.Write('atlas.json', '{"encoding": "windows-1252"}', 0);
  mFirst := SaveBytes('A.pas', BytesOf(cGreenAnsi), 1);
  SaveBytes('A.pas', BytesOf(cRedAnsi), 2);
  Plan(mFirst);
  Assert.AreEqual('grün'#13#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.Utf8WithoutBomStays;
var
  mFirst: Integer;
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes('grün'#13#10'gelb'#13#10);
  mFirst := SaveBytes('A.pas', mBytes, 1);
  Save('A.pas', 'rot'#13#10'blau'#13#10'weiß'#13#10, 2);
  Plan(mFirst);
  Assert.AreEqual(Hex(mBytes), Hex(Restored('A.pas')));
end;

procedure TAtlasLocalHistoryRestorePlanTests.BomOfNowStays;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'grün'#13#10, 1);
  SaveBytes('A.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('rot'#13#10), 2);
  Plan(mFirst);
  Assert.AreEqual(Hex(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('grün'#13#10)),
    Hex(Restored('A.pas')));
end;

procedure TAtlasLocalHistoryRestorePlanTests.LineBreaksOfNowStay;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10'zwei'#13#10, 1);
  Save('A.pas', 'eins'#10'drei'#10, 2);
  Plan(mFirst);
  Assert.AreEqual('eins'#10'zwei'#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.EmptiedFileGetsItsLineBreaks;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#10'zwei'#10, 1);
  Save('A.pas', '', 2);
  Plan(mFirst);
  Assert.AreEqual('eins'#10'zwei'#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.MixedLineBreaksComeBack;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10'zwei'#10'drei'#13#10, 1);
  Save('A.pas', 'eins'#13#10, 2);
  Plan(mFirst);
  Assert.AreEqual('eins'#13#10'zwei'#10'drei'#13#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.DeletedFileComesBack;
var
  mFirst: Integer;
begin
  FFolder.Write('atlas.json', '{"encoding": "windows-1252"}', 0);
  mFirst := SaveBytes('Src/A.pas', BytesOf(cGreenAnsi), 1);
  FFolder.Remove('Src/A.pas');
  Plan(mFirst, 'Src/A.pas');
  Assert.AreEqual(1, Integer(Length(FRestore.Edit.Operations)));
  Assert.AreEqual('A.pas', Touched);
  Assert.AreEqual('grün'#13#10, RestoredText('Src/A.pas'));
  Assert.AreEqual(Hex(BytesOf(cGreenAnsi)), Hex(Restored('Src/A.pas')));
end;

procedure TAtlasLocalHistoryRestorePlanTests.DeletedEmptyFileComesBack;
var
  mFirst: Integer;
begin
  mFirst := Save('Leer.inc', '', 1);
  FFolder.Remove('Leer.inc');
  Plan(mFirst);
  Assert.AreEqual(1, Integer(Length(FRestore.Edit.Operations)));
  Assert.AreEqual(0, Integer(Length(FRestore.Edit.Files)));
end;

procedure TAtlasLocalHistoryRestorePlanTests.UnsavedBufferIsTheBase;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10, 1);
  AddBuffer('A.pas', 'eins'#13#10'getippt'#13#10);
  Plan(mFirst);
  Assert.AreEqual('A.pas', Touched);
  Assert.AreEqual('eins'#13#10'getippt'#13#10, FRestore.Bases[0].Text);
  Assert.AreEqual('eins'#13#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.FileChangedOutsideIsTheBase;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10, 1);
  FFolder.Write('A.pas', 'von außen'#13#10, 2);
  Plan(mFirst);
  Assert.AreEqual('von außen'#13#10, FRestore.Bases[0].Text);
  Assert.AreEqual('eins'#13#10, RestoredText('A.pas'));
end;

procedure TAtlasLocalHistoryRestorePlanTests.OnlyTheFileOfTheRequest;
var
  mFirst: Integer;
begin
  Save('A.pas', 'eins', 1);
  mFirst := Save('B.pas', 'eins', 2);
  Save('A.pas', 'zwei', 3);
  Save('B.pas', 'zwei', 4);
  Save('C.pas', 'neu', 5);
  Plan(mFirst, 'A.pas');
  Assert.AreEqual('A.pas', Touched);
  Assert.AreEqual('', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.AllFilesOfTheHistory;
var
  mFirst: Integer;
begin
  Save('A.pas', 'eins', 1);
  Save('B.pas', 'eins', 2);
  mFirst := Save('C.pas', 'eins', 3);
  Save('A.pas', 'zwei', 4);
  FFolder.Remove('B.pas');
  Plan(mFirst);
  Assert.AreEqual('A.pas,B.pas', Touched);
  Assert.AreEqual('eins', RestoredText('A.pas'));
  Assert.AreEqual('eins', RestoredText('B.pas'));
  Assert.AreEqual(1, Integer(Length(FRestore.Edit.Operations)));
end;

procedure TAtlasLocalHistoryRestorePlanTests.EqualFilesStayOut;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins'#13#10, 1);
  Save('A.pas', 'zwei'#13#10, 2);
  Save('A.pas', 'eins'#10, 3);
  AddBuffer('A.pas', 'eins'#13#10);
  Plan(mFirst);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('', Skipped);
  Assert.AreEqual(0, Integer(Length(FRestore.Edit.Files)));
end;

procedure TAtlasLocalHistoryRestorePlanTests.NewAndUnknownFilesAreSkipped;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  Save('Src/Neu.pas', 'neu', 2);
  FFolder.Write('Fremd.pas', 'x', 5);
  FFolder.Minute := 6;
  Assert.AreEqual('', FFolder.Secure('Fremd.pas').Error);
  Plan(mFirst);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('Fremd.pas=Unknown,Src' + PathDelim + 'Neu.pas=Created', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.UnreadableContentIsSkipped;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  TFile.WriteAllBytes(FFolder.StoredFiles('contents')[0], TBytes.Create(1, 2, 3));
  FFolder.Write('A.pas', 'zwei', 2);
  Plan(mFirst);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('A.pas=Unreadable', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.FileOnlyInTheEditorIsSkipped;
var
  mFirst: Integer;
begin
  mFirst := Save('A.pas', 'eins', 1);
  FFolder.Remove('A.pas');
  AddBuffer('A.pas', 'eins');
  Plan(mFirst);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('A.pas=Unsaved', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.LostCharactersAreSkipped;
var
  mFirst: Integer;
begin
  FFolder.Write('atlas.json', '{"encoding": "windows-1252"}', 0);
  mFirst := SaveBytes('A.pas', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('Ω'#13#10), 1);
  SaveBytes('A.pas', BytesOf(cGreenAnsi), 2);
  Plan(mFirst);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('A.pas=Encoding', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.EntryGoneMeansNothingToDo;
begin
  Save('A.pas', 'eins', 1);
  Plan(99);
  Assert.AreEqual(0, FRestore.Entry.Id);
  Assert.AreEqual('', Touched);
  Assert.AreEqual('', Skipped);
end;

procedure TAtlasLocalHistoryRestorePlanTests.OneFileOpensInTheEditor;
var
  mFirst: Integer;
begin
  // Das Protokoll nimmt eine einzelne geänderte Datei nicht auf: Nur der Editor nimmt sie zurück.
  mFirst := Save('A.pas', 'eins', 1);
  Save('A.pas', 'zwei', 2);
  Plan(mFirst);
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasLocalHistoryRestorePlan.Policy(FRestore, TAtlasUnopenedPolicy.WriteToDisk, True));
  FFolder.Remove('A.pas');
  Plan(mFirst);
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.WriteToDisk,
    TAtlasLocalHistoryRestorePlan.Policy(FRestore, TAtlasUnopenedPolicy.WriteToDisk, True),
    'eine neue Datei nimmt das Protokoll auf');
end;

procedure TAtlasLocalHistoryRestorePlanTests.SeveralFilesFollowTheSetting;
var
  mFirst: Integer;
begin
  Save('A.pas', 'eins', 1);
  mFirst := Save('B.pas', 'eins', 2);
  Save('A.pas', 'zwei', 3);
  Save('B.pas', 'zwei', 4);
  Plan(mFirst);
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.WriteToDisk,
    TAtlasLocalHistoryRestorePlan.Policy(FRestore, TAtlasUnopenedPolicy.WriteToDisk, True));
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasLocalHistoryRestorePlan.Policy(FRestore, TAtlasUnopenedPolicy.OpenInEditor, True));
end;

procedure TAtlasLocalHistoryRestorePlanTests.WithoutJournalEverythingOpens;
var
  mFirst: Integer;
begin
  Save('A.pas', 'eins', 1);
  mFirst := Save('B.pas', 'eins', 2);
  Save('A.pas', 'zwei', 3);
  Save('B.pas', 'zwei', 4);
  Plan(mFirst);
  Assert.AreEqual<TAtlasUnopenedPolicy>(TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasLocalHistoryRestorePlan.Policy(FRestore, TAtlasUnopenedPolicy.WriteToDisk, False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryRestorePlanTests);

end.
