unit Atlas.IDE.VersionControl.Shelf.Providers.Flow.Tests;

// Abläufe des Beiseitelegens (#898): ablegen vor dem Zurücksetzen, Revision nachtragen, wieder anwenden auch nach zehn
// neuen Zeilen darüber, Vergleich bei einem Konflikt, umbenennen, verwerfen und zurückholen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.Framework.Hunks.Shelf,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasShelfFlowTests = class
  private
    FLanguage: TAtlasLanguage;
    FFlow: IAtlasShelfFlow;
    FStore: IAtlasShelfStore;
    /// <summary>Text der einzigen Datei.</summary>
    FText: string;
    /// <summary>Gibt es die Datei?</summary>
    FExists: Boolean;
    /// <summary>Protokoll der Aufrufe.</summary>
    FLog: TArray<string>;
    FEdit: TAtlasLineEdit;
    FEditError: string;
    FAnswer: string;
    FStoreFails: Boolean;
    /// <summary>Lässt sich ein Eintrag nicht löschen?</summary>
    FRemoveFails: Boolean;
    /// <summary>Läuft, während der Benutzer nach dem Namen gefragt wird; nil ohne.</summary>
    FWhileAsking: TProc;
    /// <summary>Wartende Antwort auf die Frage nach der Revision.</summary>
    FRevisionDone: TProc<string>;
    /// <summary>Vergleichsbasis in der Frage nach der Revision.</summary>
    FRevisionBase: string;
    /// <summary>Dienste, die ins Protokoll schreiben.</summary>
    function Services: TAtlasShelfServices;
    procedure Log(const AText: string);
    /// <summary>Legt die Änderung der dritten Zeile beiseite; ARevert ist das Ergebnis des Zurücksetzens.</summary>
    function Take(ARevert: Boolean): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TakeStoresBeforeItReverts;
    [Test]
    procedure TakeKeepsTheSourceWhenStoringFails;
    [Test]
    procedure TakeLeavesNoEntryWhenRevertFails;
    [Test]
    procedure RevisionArrivesLater;
    [Test]
    procedure RevisionAfterTheEndIsIgnored;
    [Test]
    procedure RevisionOfARemovedEntryIsIgnored;
    [Test]
    procedure ApplyInsertsTheBlock;
    [Test]
    procedure ApplyFollowsTenNewLines;
    [Test]
    procedure ApplyShowsAConflict;
    [Test]
    procedure ApplyKeepsTheEntryAfterAnError;
    /// <summary>Eingesetzt, aber noch in der Liste: Das steht in der Meldung, sonst wendet der Benutzer den Block ein
    /// zweites Mal an.</summary>
    [Test]
    procedure ApplyTellsWhenTheEntryStays;
    [Test]
    procedure ApplyNeedsTheFile;
    [Test]
    procedure ApplyFillsAnEmptyFile;
    [Test]
    procedure RenameTrimsTheName;
    /// <summary>Was während der Frage nach dem Namen gespeichert wurde, bleibt.</summary>
    [Test]
    procedure RenameKeepsWhatCameMeanwhile;
    [Test]
    procedure DiscardAndUndo;
  end;

implementation

uses
  Atlas.IDE.VersionControl.Shelf.Providers.Flow,
  Atlas.IDE.VersionControl.Shelf.Hosting.View;

type
  /// <summary>Ablage im Speicher.</summary>
  TMemoryShelf = class(TInterfacedObject, IAtlasShelfStore)
  private
    FTests: TAtlasShelfFlowTests;
    FEntries: TAtlasShelfEntries;
    FRemoved: TAtlasShelfEntries;
  public
    constructor Create(ATests: TAtlasShelfFlowTests);
    function Entries: TAtlasShelfEntries;
    function Add(var AEntry: TAtlasShelfEntry): Boolean;
    function Reload(var AEntry: TAtlasShelfEntry): Boolean;
    function Update(const AEntry: TAtlasShelfEntry): Boolean;
    function Remove(const AEntry: TAtlasShelfEntry): Boolean;
    procedure Drop(const AEntry: TAtlasShelfEntry);
    function CanUndo: Boolean;
    function Undo: Boolean;
  end;

{ TMemoryShelf }

constructor TMemoryShelf.Create(ATests: TAtlasShelfFlowTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TMemoryShelf.Entries: TAtlasShelfEntries;
begin
  Result := FEntries;
end;

function TMemoryShelf.Add(var AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := not FTests.FStoreFails;
  if Result then
  begin
    AEntry.Id := 'e1';
    FEntries := [AEntry];
    FTests.Log('store');
  end;
end;

function TMemoryShelf.Reload(var AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := FEntries <> nil;
  if Result then
  begin
    AEntry := FEntries[0];
  end;
end;

function TMemoryShelf.Update(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := (FEntries <> nil) and not FTests.FStoreFails;
  if Result then
  begin
    FEntries := [AEntry];
  end;
end;

function TMemoryShelf.Remove(const AEntry: TAtlasShelfEntry): Boolean;
begin
  Result := (FEntries <> nil) and not FTests.FRemoveFails;
  // Ein vergeblicher Versuch lässt das Zurückholen stehen, wie in der echten Ablage.
  if Result then
  begin
    FRemoved := FEntries;
    FEntries := nil;
  end;
end;

procedure TMemoryShelf.Drop(const AEntry: TAtlasShelfEntry);
begin
  FEntries := nil;
end;

function TMemoryShelf.CanUndo: Boolean;
begin
  Result := FRemoved <> nil;
end;

function TMemoryShelf.Undo: Boolean;
begin
  Result := CanUndo;
  if Result then
  begin
    FEntries := FRemoved;
    FRemoved := nil;
  end;
end;

/// <summary>Ergebnis ANotice, wie der Benutzer es liest.</summary>
function Said(const ANotice: TAtlasShelfNotice): string;
begin
  Result := TAtlasShelfView.NoticeText(ANotice);
end;

{ TAtlasShelfFlowTests }

procedure TAtlasShelfFlowTests.Log(const AText: string);
begin
  SetLength(FLog, Length(FLog) + 1);
  FLog[High(FLog)] := AText;
end;

function TAtlasShelfFlowTests.Services: TAtlasShelfServices;
begin
  Result := Default(TAtlasShelfServices);
  Result.Store := FStore;
  Result.CurrentText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := FText;
      Result := FExists;
    end;
  Result.MethodAt :=
    function(AFileName: string; ALine: Integer): string
    begin
      Result := 'M' + IntToStr(ALine);
    end;
  Result.LoadRevision :=
    procedure(AFileName, ABase: string; ADone: TProc<string>)
    begin
      FRevisionBase := ABase;
      FRevisionDone := ADone;
    end;
  Result.ApplyEdit :=
    function(const AFileName: string; const AEdit: TAtlasLineEdit): string
    begin
      FEdit := AEdit;
      Log('edit');
      Result := FEditError;
    end;
  Result.ShowPlace :=
    function(AFileName: string; ALine: Integer): Boolean
    begin
      Log(Format('show %d', [ALine]));
      Result := FExists;
    end;
  Result.Compare :=
    procedure(AFileName, AOld, ANew: string)
    begin
      Log('compare ' + AFileName + ' ' + AOld.Replace(#10, '|') + ' > ' + ANew.Replace(#10, '|'));
    end;
  Result.Ask :=
    function(var AName: string): Boolean
    begin
      if Assigned(FWhileAsking) then
      begin
        FWhileAsking();
      end;
      Result := FAnswer <> '';
      AName := FAnswer;
    end;
  Result.Tell :=
    procedure(ANotice: TAtlasShelfNotice)
    begin
      Log('message ' + TAtlasShelfView.NoticeText(ANotice));
    end;
end;

procedure TAtlasShelfFlowTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FText := 'eins'#10'zwei'#10'drei'#10'vier'#10'fünf';
  FExists := True;
  FEditError := '';
  FAnswer := '';
  FStoreFails := False;
  FRemoveFails := False;
  FWhileAsking := nil;
  FStore := TMemoryShelf.Create(Self);
  FFlow := TAtlasShelfFlow.Create(Services);
  FLog := nil;
end;

procedure TAtlasShelfFlowTests.TearDown;
begin
  FFlow := nil;
  FStore := nil;
  FWhileAsking := nil;
  FRevisionDone := nil;
  FEdit := Default(TAtlasLineEdit);
  FText := '';
  FRevisionBase := '';
  FEditError := '';
  FAnswer := '';
  FLog := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasShelfFlowTests.Take(ARevert: Boolean): Boolean;
var
  mHunk: TAtlasShelvedHunk;
begin
  mHunk := Default(TAtlasShelvedHunk);
  mHunk.Line := 2;
  mHunk.Before := ['zwei'];
  mHunk.OldLines := ['drei'];
  mHunk.NewLines := ['DREI', 'DREI-B'];
  mHunk.After := ['vier'];
  Result := FFlow.Take('Kasse.pas', 'upstream', mHunk,
    function: Boolean
    begin
      Log('revert');
      Result := ARevert;
    end,
    procedure
    begin
      Log('changed');
    end);
end;

procedure TAtlasShelfFlowTests.TakeStoresBeforeItReverts;
var
  mEntry: TAtlasShelfEntry;
begin
  Assert.IsTrue(Take(True));
  Assert.AreEqual('store|revert|message Block beiseitegelegt: M3. Er steht unter Atlas › Versionsverwaltung › ' +
    'Beiseitegelegte Blöcke.|changed', string.Join('|', FLog));
  mEntry := FStore.Entries[0];
  Assert.AreEqual('Kasse.pas', mEntry.FileName);
  Assert.AreEqual('upstream', mEntry.Base);
  Assert.AreEqual('M3', mEntry.Method);
  Assert.AreEqual('DREI|DREI-B', string.Join('|', mEntry.Hunk.NewLines));
end;

procedure TAtlasShelfFlowTests.TakeKeepsTheSourceWhenStoringFails;
begin
  FStoreFails := True;
  Assert.IsFalse(Take(True));
  Assert.AreEqual(1, Integer(Length(FLog)));
  Assert.IsTrue(FLog[0].StartsWith('message Der Block lässt sich nicht speichern'));
end;

procedure TAtlasShelfFlowTests.TakeLeavesNoEntryWhenRevertFails;
begin
  Assert.IsFalse(Take(False));
  Assert.AreEqual('store|revert', string.Join('|', FLog));
  Assert.IsTrue(FStore.Entries = nil);
  Assert.IsFalse(FStore.CanUndo);
end;

procedure TAtlasShelfFlowTests.RevisionArrivesLater;
var
  mEntry: TAtlasShelfEntry;
begin
  Take(True);
  // Der Name kam vor der Revision: Beides bleibt.
  mEntry := FStore.Entries[0];
  mEntry.Name := 'Rabatt';
  FStore.Update(mEntry);
  FLog := nil;
  Assert.AreEqual('upstream', FRevisionBase, 'Stand, aus dem die alten Zeilen stammen');
  FRevisionDone('r42');
  Assert.AreEqual('r42', FStore.Entries[0].Revision);
  Assert.AreEqual('Rabatt', FStore.Entries[0].Name);
  Assert.AreEqual('changed', string.Join('|', FLog));
  FLog := nil;
  FRevisionDone('');
  Assert.AreEqual('r42', FStore.Entries[0].Revision);
  Assert.IsTrue(FLog = nil);
end;

procedure TAtlasShelfFlowTests.RevisionAfterTheEndIsIgnored;
begin
  Take(True);
  FFlow := nil;
  FLog := nil;
  FRevisionDone('r42');
  Assert.AreEqual('', FStore.Entries[0].Revision);
  Assert.IsTrue(FLog = nil);
end;

procedure TAtlasShelfFlowTests.RevisionOfARemovedEntryIsIgnored;
begin
  Take(True);
  FFlow.Discard(FStore.Entries[0]);
  FRevisionDone('r42');
  Assert.IsTrue(FStore.Entries = nil);
end;

procedure TAtlasShelfFlowTests.ApplyInsertsTheBlock;
begin
  Take(True);
  FLog := nil;
  Assert.AreEqual('Wieder angewendet: Kasse.pas, Zeile 3. „Zurückholen“ legt den Block erneut in die Liste.',
    Said(FFlow.Apply(FStore.Entries[0])));
  Assert.AreEqual('edit|show 3', string.Join('|', FLog));
  Assert.AreEqual(2, FEdit.StartLine);
  Assert.IsTrue(FEdit.NewText.StartsWith('DREI'#10'DREI-B'));
  Assert.IsTrue(FStore.Entries = nil);
  Assert.IsTrue(FStore.CanUndo);
end;

procedure TAtlasShelfFlowTests.ApplyFollowsTenNewLines;
begin
  Take(True);
  FText := StringOfChar(#10, 10) + FText;
  FFlow.Apply(FStore.Entries[0]);
  Assert.AreEqual(12, FEdit.StartLine);
  Assert.IsTrue(FStore.Entries = nil);
end;

procedure TAtlasShelfFlowTests.ApplyShowsAConflict;
begin
  Take(True);
  FText := 'eins'#10'zwei'#10'anders'#10'vier';
  FLog := nil;
  Assert.AreEqual('Die Stelle in Kasse.pas hat sich geändert. Übernehmen Sie den Block aus dem Vergleich von Hand.',
    Said(FFlow.Apply(FStore.Entries[0])));
  Assert.AreEqual('compare Kasse.pas zwei|anders|vier > zwei|DREI|DREI-B|vier', string.Join(';', FLog));
  Assert.AreEqual(1, Integer(Length(FStore.Entries)));
end;

procedure TAtlasShelfFlowTests.ApplyKeepsTheEntryAfterAnError;
begin
  Take(True);
  FEditError := 'schreibgeschützt';
  Assert.AreEqual('schreibgeschützt', Said(FFlow.Apply(FStore.Entries[0])));
  Assert.AreEqual(1, Integer(Length(FStore.Entries)));
end;

procedure TAtlasShelfFlowTests.ApplyTellsWhenTheEntryStays;
begin
  Take(True);
  FRemoveFails := True;
  FLog := nil;
  Assert.IsTrue(Said(FFlow.Apply(FStore.Entries[0])).StartsWith('Der Eintrag lässt sich nicht löschen'));
  Assert.AreEqual('edit|show 3', string.Join('|', FLog));
end;

procedure TAtlasShelfFlowTests.ApplyNeedsTheFile;
begin
  Take(True);
  FExists := False;
  Assert.AreEqual('Kasse.pas gibt es nicht mehr. Der Block bleibt in der Liste.', Said(FFlow.Apply(FStore.Entries[0])));
  Assert.AreEqual('Kasse.pas lässt sich nicht öffnen.', Said(FFlow.ShowPlace(FStore.Entries[0])));
  Assert.AreEqual(1, Integer(Length(FStore.Entries)));
end;

procedure TAtlasShelfFlowTests.ApplyFillsAnEmptyFile;
var
  mEntry: TAtlasShelfEntry;
begin
  // Neue Datei: Nach dem Beiseitelegen aller Zeilen ist sie leer, gibt es aber noch.
  mEntry := Default(TAtlasShelfEntry);
  mEntry.FileName := 'Kasse.pas';
  mEntry.Hunk.NewLines := ['eins', 'zwei'];
  mEntry.Hunk.After := [''];
  FStore.Add(mEntry);
  FText := '';
  Assert.AreEqual('Wieder angewendet: Kasse.pas, Zeile 1. „Zurückholen“ legt den Block erneut in die Liste.',
    Said(FFlow.Apply(mEntry)));
  Assert.AreEqual(0, FEdit.StartLine);
  Assert.AreEqual('eins' + sLineBreak + 'zwei' + sLineBreak, FEdit.NewText);
end;

procedure TAtlasShelfFlowTests.RenameTrimsTheName;
begin
  Take(True);
  Assert.AreEqual('', Said(FFlow.Rename(FStore.Entries[0])));
  Assert.AreEqual('', FStore.Entries[0].Name);
  FAnswer := ' Rabatt ';
  Assert.AreEqual('', Said(FFlow.Rename(FStore.Entries[0])));
  Assert.AreEqual('Rabatt', FStore.Entries[0].Name);
  FStoreFails := True;
  Assert.AreEqual('Der Name lässt sich nicht speichern.', Said(FFlow.Rename(FStore.Entries[0])));
end;

procedure TAtlasShelfFlowTests.RenameKeepsWhatCameMeanwhile;
begin
  Take(True);
  FAnswer := 'Rabatt';
  FWhileAsking :=
    procedure
    begin
      FRevisionDone('r42');
    end;
  Assert.AreEqual('', Said(FFlow.Rename(FStore.Entries[0])));
  Assert.AreEqual('Rabatt', FStore.Entries[0].Name);
  Assert.AreEqual('r42', FStore.Entries[0].Revision);
end;

procedure TAtlasShelfFlowTests.DiscardAndUndo;
var
  mEntry: TAtlasShelfEntry;
begin
  Take(True);
  mEntry := FStore.Entries[0];
  Assert.AreEqual('', Said(FFlow.Discard(mEntry)));
  Assert.IsTrue(FStore.Entries = nil);
  Assert.IsTrue(Said(FFlow.Discard(mEntry)).StartsWith('Der Eintrag lässt sich nicht löschen'));
  FStore.Undo;
  Assert.AreEqual('', Said(FFlow.Discard(FStore.Entries[0])));
  Assert.AreEqual('', Said(FFlow.Undo));
  Assert.AreEqual(1, Integer(Length(FStore.Entries)));
  Assert.IsTrue(Said(FFlow.Undo).StartsWith('Der Eintrag lässt sich nicht zurückholen'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasShelfFlowTests);

end.
