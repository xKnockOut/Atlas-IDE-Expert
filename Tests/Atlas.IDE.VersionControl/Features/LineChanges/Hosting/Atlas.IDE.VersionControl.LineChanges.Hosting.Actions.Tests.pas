/// <summary>Tests für die Befehle zu einem Block der Änderungsmarken (#898): wann es sie gibt und was sie
/// melden.</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.Actions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services,
  Atlas.Tests.LineWatchFake;

type
  /// <summary>Tests von TAtlasLineActions mit einem Stand über nachgestellter Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineActionsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Umgebung des Stands.</summary>
    FFake: TFakeLineWatch;
    /// <summary>Verglichene Datei.</summary>
    FWatch: IAtlasLineWatch;
    /// <summary>Prüfling.</summary>
    FActions: TAtlasLineActions;
    /// <summary>Zeilen in der Meldungsansicht.</summary>
    FMessages: TArray<string>;
    /// <summary>Dienste des Prüflings; nach einer Änderung Renew rufen.</summary>
    FServices: TAtlasLineChangesServices;
    /// <summary>Prüfling neu über FServices.</summary>
    procedure Renew;
    /// <summary>Beiseitegelegte Blöcke in FMessages schreiben; zurückgesetzt wird nur mit ARevert.</summary>
    procedure OfferShelf(ARevert: Boolean);
  public
    /// <summary>Verglichene Datei: Block 0 ist gestaged, Block 1 nicht.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>„Block stagen“ fehlt unter SVN und ohne Arbeitskopie, ohne Marken und ausgeschaltet.</summary>
    [Test]
    procedure StageOnlyUnderGit;
    /// <summary>Stagen gibt es nur für einen Block, der noch nicht im Staging-Bereich steht.</summary>
    [Test]
    procedure AvailablePerBlock;
    /// <summary>Block an der Zeile; -1 ohne.</summary>
    [Test]
    procedure ChangeAtLine;
    /// <summary>Kein Block und ein laufender Vergleich stehen in der Meldungsansicht.</summary>
    [Test]
    procedure CheckTellsWhy;
    /// <summary>Stagen meldet nur, was nicht ging.</summary>
    [Test]
    procedure StageTellsOnlyFailures;
    /// <summary>Steht die Datei nicht im Staging-Bereich, meldet „Block stagen“ das und fragt Git nicht.</summary>
    [Test]
    procedure StageNeedsTheIndex;
    /// <summary>„Zurücksetzen“ stellt genau den gewählten Block im Puffer auf die Basis zurück.</summary>
    [Test]
    procedure RevertRestoresOneBlock;
    /// <summary>Nimmt der Puffer die Änderung nicht an, steht der Grund in der Meldungsansicht.</summary>
    [Test]
    procedure FailedRevertTellsWhy;
    /// <summary>„Beiseitelegen“ übergibt Block und Umgebung bis zum nächsten Block (d); erst die Ablage setzt den
    /// Puffer zurück.</summary>
    [Test]
    procedure ShelveHandsOverTheBlock;
    /// <summary>Scheitert das Zurücksetzen, erfährt es die Ablage.</summary>
    [Test]
    procedure ShelfLearnsOfFailedRevert;
    /// <summary>Ablage und Vergleich nach Methoden stehen nur da, wenn es sie gerade gibt.</summary>
    [Test]
    procedure OptionalActionsNeedTheirService;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.VersionControl.LineChanges.Contract.Staging,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

type
  /// <summary>Übernimmt Änderungen in den Puffer der Umgebung oder scheitert mit einem festen Grund.</summary>
  TBufferEdits = class(TInterfacedObject, IAtlasCodeEdits)
  private
    FOwner: TFakeLineWatch;
    FError: string;
  public
    /// <summary>Ändert den Puffer von AOwner; mit AError bleibt er stehen.</summary>
    constructor Create(AOwner: TFakeLineWatch; const AError: string);
    /// <inheritdoc/>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <inheritdoc/>
    function CurrentText(const AFileName: string): string;
    /// <inheritdoc/>
    procedure SyncOpenBuffers;
    /// <inheritdoc/>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

{ TBufferEdits }

constructor TBufferEdits.Create(AOwner: TFakeLineWatch; const AError: string);
begin
  inherited Create;
  FOwner := AOwner;
  FError := AError;
end;

function TBufferEdits.Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
  const AAction: string): TAtlasWorkspaceEditResult;
begin
  Result := Default(TAtlasWorkspaceEditResult);
  Result.Error := FError;
  Assert.AreEqual(1, Integer(Length(AEdit.Files)));
  Assert.AreEqual(FOwner.FileName, AEdit.Files[0].FileName);
  if FError = '' then
  begin
    FOwner.Text := TLspEdits.Apply(FOwner.Text, AEdit.Files[0].Edits);
    Result.Files := 1;
  end;
end;

function TBufferEdits.CurrentText(const AFileName: string): string;
begin
  Result := FOwner.Text;
end;

procedure TBufferEdits.SyncOpenBuffers;
begin
  // Ohne Sitzung nichts abzugleichen.
end;

function TBufferEdits.Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
begin
  Result := True;
end;

{ TAtlasLineActionsTests }

procedure TAtlasLineActionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FMessages := nil;
  FFake := TFakeLineWatch.Create;
  FWatch := FFake.Ready;
  FServices := Default(TAtlasLineChangesServices);
  FServices.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + TArray<string>.Create(AText);
    end;
  Renew;
end;

procedure TAtlasLineActionsTests.Renew;
begin
  FreeAndNil(FActions);
  FActions := TAtlasLineActions.Create(FWatch, FServices);
end;

procedure TAtlasLineActionsTests.OfferShelf(ARevert: Boolean);
begin
  FServices.Shelf.Ready :=
    function: Boolean
    begin
      Result := True;
    end;
  FServices.Shelf.Take :=
    procedure(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk; const ARestore: TFunc<Boolean>)
    begin
      FMessages := FMessages + TArray<string>.Create(Format('%s %d: %s|%s>%s|%s', [ABase, AHunk.Line,
        string.Join(',', AHunk.Before), string.Join(',', AHunk.OldLines), string.Join(',', AHunk.NewLines),
        string.Join(',', AHunk.After)]));
      if ARevert then
      begin
        FMessages := FMessages + TArray<string>.Create(BoolToStr(ARestore(), True));
      end;
    end;
  Renew;
end;

procedure TAtlasLineActionsTests.TearDown;
begin
  FreeAndNil(FActions);
  FWatch := nil;
  FreeAndNil(FFake);
  FServices := Default(TAtlasLineChangesServices);
  FMessages := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLineActionsTests.StageOnlyUnderGit;
begin
  Assert.IsTrue(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.Svn));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, True, TAtlasVcsKind.None));
  Assert.IsFalse(TAtlasLineActions.StageOffered(False, True, TAtlasVcsKind.Git));
  Assert.IsFalse(TAtlasLineActions.StageOffered(True, False, TAtlasVcsKind.Git));
end;

procedure TAtlasLineActionsTests.AvailablePerBlock;
begin
  Assert.AreEqual('Zurücksetzen', string.Join('|', TAtlasLineActions.Captions(FActions.Available(0))));
  Assert.AreEqual('Zurücksetzen|Block stagen', string.Join('|', TAtlasLineActions.Captions(FActions.Available(1))));
end;

procedure TAtlasLineActionsTests.ChangeAtLine;
begin
  Assert.AreEqual(-1, FActions.ChangeAt(0));
  Assert.AreEqual(0, FActions.ChangeAt(1));
  Assert.AreEqual(1, FActions.ChangeAt(3));
  FFake.Text := 'a';
  FFake.Track(FWatch);
  Assert.AreEqual(-1, FActions.ChangeAt(1), 'der Vergleich gilt nicht mehr');
end;

procedure TAtlasLineActionsTests.CheckTellsWhy;
begin
  Assert.IsTrue(FActions.Check(1));
  Assert.AreEqual(0, Integer(Length(FMessages)));
  Assert.IsFalse(FActions.Check(-1));
  FFake.Text := 'a';
  Assert.IsFalse(FActions.Check(1), 'seit dem letzten Takt getippt');
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.NoChangeHere) + '|' +
    TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.CompareRunning), string.Join('|', FMessages));
end;

procedure TAtlasLineActionsTests.StageTellsOnlyFailures;
begin
  FActions.Run(TAtlasLineAction.Stage, 1);
  FFake.StepAll;
  Assert.AreEqual(0, Integer(Length(FMessages)), 'Erfolg zeigen die Marken');
  FActions.Run(TAtlasLineAction.Stage, 0);
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageUpToDate), string.Join('|',
    FMessages));
  FMessages := nil;
  FFake.StageOutcome := TAtlasStageOutcome.Unencodable;
  FActions.Run(TAtlasLineAction.Stage, 1);
  // Die Antwort kommt auch an, wenn es die Befehle nicht mehr gibt.
  FreeAndNil(FActions);
  FFake.StepAll;
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageUnencodable), string.Join('|',
    FMessages));
  FMessages := nil;
end;

procedure TAtlasLineActionsTests.StageNeedsTheIndex;
begin
  FFake.Staged := nil;
  FWatch := FFake.Ready;
  Renew;
  Assert.AreEqual('Zurücksetzen', string.Join('|', TAtlasLineActions.Captions(FActions.Available(1))));
  FActions.Run(TAtlasLineAction.Stage, 1);
  Assert.AreEqual(0, Integer(Length(FFake.Work)), 'keine Anfrage an Git');
  Assert.AreEqual(TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.StageNotHere),
    string.Join('|', FMessages));
end;

procedure TAtlasLineActionsTests.RevertRestoresOneBlock;
begin
  FServices.CodeEdits := TBufferEdits.Create(FFake, '');
  Renew;
  FActions.Run(TAtlasLineAction.Revert, 0);
  Assert.AreEqual('a'#10'b'#10'c'#10'd', FFake.Text);
  Assert.AreEqual(0, Integer(Length(FMessages)));
  FActions.Run(TAtlasLineAction.Revert, 1);
  Assert.AreEqual('a'#10'b'#10'c'#10'd', FFake.Text, 'der Vergleich gilt dem alten Puffer');
  FFake.Settle(FWatch);
  FActions.Run(TAtlasLineAction.Revert, 0);
  Assert.AreEqual('a'#10'b'#10'c', FFake.Text, 'angehängte Zeile');
end;

procedure TAtlasLineActionsTests.FailedRevertTellsWhy;
begin
  FServices.CodeEdits := TBufferEdits.Create(FFake, 'schreibgeschützt');
  Renew;
  FActions.Run(TAtlasLineAction.Revert, 0);
  Assert.AreEqual('a'#10'neu'#10'c'#10'd', FFake.Text);
  Assert.AreEqual(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, ['schreibgeschützt']), string.Join('|', FMessages));
end;

procedure TAtlasLineActionsTests.ShelveHandsOverTheBlock;
begin
  FServices.CodeEdits := TBufferEdits.Create(FFake, '');
  OfferShelf(False);
  FActions.Run(TAtlasLineAction.Shelve, 0);
  Assert.AreEqual('workingCopy 1: a|b>neu|c', string.Join(';', FMessages));
  Assert.AreEqual('a'#10'neu'#10'c'#10'd', FFake.Text, 'die Ablage hat noch nicht zugestimmt');
  FMessages := nil;
  OfferShelf(True);
  FActions.Run(TAtlasLineAction.Shelve, 0);
  Assert.AreEqual('workingCopy 1: a|b>neu|c;True', string.Join(';', FMessages));
  Assert.AreEqual('a'#10'b'#10'c'#10'd', FFake.Text);
end;

procedure TAtlasLineActionsTests.ShelfLearnsOfFailedRevert;
begin
  FServices.CodeEdits := TBufferEdits.Create(FFake, 'schreibgeschützt');
  OfferShelf(True);
  FActions.Run(TAtlasLineAction.Shelve, 0);
  Assert.AreEqual('False', FMessages[High(FMessages)]);
  Assert.AreEqual('a'#10'neu'#10'c'#10'd', FFake.Text);
end;

procedure TAtlasLineActionsTests.OptionalActionsNeedTheirService;
var
  mCompared: Integer;
begin
  mCompared := 0;
  OfferShelf(False);
  FServices.UnitCompare.Ready :=
    function(AFileName: string): Boolean
    begin
      Result := AFileName = FFake.FileName;
    end;
  FServices.UnitCompare.Editor :=
    procedure
    begin
      Inc(mCompared);
    end;
  Renew;
  Assert.AreEqual(4, Integer(Length(FActions.Available(1))));
  Assert.AreEqual(Ord(TAtlasLineAction.Shelve), Ord(FActions.Available(1)[1]));
  Assert.AreEqual(Ord(TAtlasLineAction.CompareUnit), Ord(FActions.Available(1)[3]));
  FActions.Run(TAtlasLineAction.CompareUnit, 1);
  Assert.AreEqual(1, mCompared);
  FServices.Shelf.Ready :=
    function: Boolean
    begin
      Result := False;
    end;
  FServices.UnitCompare.Ready :=
    function(AFileName: string): Boolean
    begin
      Result := False;
    end;
  Renew;
  Assert.AreEqual(2, Integer(Length(FActions.Available(1))), 'ausgeschaltet');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineActionsTests);

end.
