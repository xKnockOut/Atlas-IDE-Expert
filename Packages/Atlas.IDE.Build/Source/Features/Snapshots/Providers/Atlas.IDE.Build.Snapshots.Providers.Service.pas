/// <summary>„Was hat den Build kaputt gemacht?“: Stand nach erfolgreichem Build merken lassen, nach einem Fehlschlag
/// die Änderungen melden und vergleichen.</summary>
/// <remarks>
/// „Was hat den Build kaputt gemacht?“ (#555): Nach jedem erfolgreichen Build des Benutzers lässt die Unit den Server
/// den Stand der Quelltexte des Projekts merken (atlas.server.buildSnapshots, nur Geändertes, die letzten
/// build.snapshots Stände). Scheitert ein Build, fragt sie den Server nach den seither geänderten Dateien, stellt die
/// mit Fehlern nach vorn und meldet sie in der Gruppe Atlas des Meldungsfensters; der Befehl bietet sie zur Auswahl
/// an und zeigt den Unterschied einer Datei zu ihrem Stand beim letzten erfolgreichen Build. Hintergrundläufe von
/// Atlas und Builds auf Anfrage eines Assistenten zählen nicht. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Snapshots.Providers.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Snapshots.Contract;

type
  /// <summary>Ablauf: Stand merken, Änderungen melden, vergleichen; hält die Fehler des letzten Builds.</summary>
  TAtlasSnapshotService = class(TInterfacedObject, IAtlasSnapshots)
  private
    FServices: TAtlasSnapshotServices;
    /// <summary>Dateien mit Fehlern des letzten gescheiterten Builds von FErrorProject.</summary>
    FErrors: TArray<string>;
    FErrorProject: string;
    /// <summary>Argumente von atlas.server.buildSnapshots für das Ziel ATarget, die Art AMode und die Datei
    /// AFile.</summary>
    function Arguments(const ATarget: TAtlasSnapshotTarget; const AMode: string; const AFile: string): string;
    /// <summary>Lässt den Server den Stand von ATarget merken.</summary>
    procedure Store(const ATarget: TAtlasSnapshotTarget);
    /// <summary>Liest die Antwort auf das Merken und meldet die Änderungen weiter.</summary>
    procedure StoreAnswered(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; const AAnswer: string);
    /// <summary>Meldet das Merken an den Dienst Stored, wenn es ihn gibt.</summary>
    procedure NotifyStored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime; AKnown: Boolean;
      const AChanges: TArray<TAtlasSnapshotChange>);
    /// <summary>Fragt den Server nach den Änderungen seit dem letzten erfolgreichen Build von ATarget; auf Befehl
    /// (AInteractive) meldet es einen fehlenden Server.</summary>
    procedure Query(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean);
    /// <summary>Liest die Antwort mit den Änderungen und meldet oder bietet sie an.</summary>
    procedure QueryAnswered(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean; const AAnswer: string);
    /// <summary>Meldet „keine Änderung“, bietet die Änderungen auf Befehl zur Auswahl an oder schreibt sie als
    /// Meldungen.</summary>
    procedure Report(const AChanges: TArray<TAtlasSnapshotChange>; AInteractive: Boolean;
      const ATarget: TAtlasSnapshotTarget; const ATime: string);
    /// <summary>Bietet die Änderungen im Hauptthread zur Auswahl an und vergleicht die gewählte Datei.</summary>
    procedure Offer(const AChanges: TArray<TAtlasSnapshotChange>; const ATarget: TAtlasSnapshotTarget;
      const ATime: string);
    /// <summary>Zeigt den Unterschied der Datei zu ihrem alten Stand; neue Dateien gegen einen leeren Text.</summary>
    procedure Compare(const AChange: TAtlasSnapshotChange; const ATarget: TAtlasSnapshotTarget);
    /// <summary>Liest den alten Stand aus der Antwort und zeigt den Unterschied zum jetzigen Text.</summary>
    procedure OldAnswered(const AChange: TAtlasSnapshotChange; const AAnswer: string);
    /// <summary>Dateien mit Fehlern des letzten gescheiterten Builds von AProject.</summary>
    function ErrorsOf(const AProject: string): TArray<string>;
  public
    /// <summary>Merkt die Dienste der IDE.</summary>
    constructor Create(const AServices: TAtlasSnapshotServices);
    /// <inheritdoc/>
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure Show;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.Snapshots.Internals.Answers,
  Atlas.IDE.Build.Snapshots.Internals.Texts;

const
  cShownInMessage = 6;

{ TAtlasSnapshotService }

constructor TAtlasSnapshotService.Create(const AServices: TAtlasSnapshotServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasSnapshotService.Arguments(const ATarget: TAtlasSnapshotTarget; const AMode: string;
  const AFile: string): string;
begin
  Result := '[{"project":' + TJsonText.Quote(ATarget.Project) + ',"config":' + TJsonText.Quote(ATarget.Configuration) +
    ',"platform":' + TJsonText.Quote(ATarget.Platform) + ',"mode":' + TJsonText.Quote(AMode) + ',"keep":' +
    IntToStr(FServices.Keep()) + ',"file":' + TJsonText.Quote(AFile) + '}]';
end;

function TAtlasSnapshotService.ErrorsOf(const AProject: string): TArray<string>;
begin
  Result := nil;
  if TPathKeys.Same(AProject, FErrorProject) then
  begin
    Result := FErrors;
  end;
end;

procedure TAtlasSnapshotService.NotifyStored(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
  AKnown: Boolean; const AChanges: TArray<TAtlasSnapshotChange>);
begin
  if Assigned(FServices.Stored) then
  begin
    FServices.Stored(ATarget, ATime, AKnown, AChanges);
  end;
end;

procedure TAtlasSnapshotService.StoreAnswered(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
  const AAnswer: string);
var
  mRoot: TJSONObject;
  mKnown: Boolean;
  mChanges: TArray<TAtlasSnapshotChange>;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    NotifyStored(ATarget, ATime, False, nil);
    Exit;
  end;
  try
    mKnown := TJsonRead.Flag(mRoot, 'known');
    mChanges := TAtlasSnapshotAnswers.ReadChanges(mRoot, nil);
  finally
    mRoot.Free;
  end;
  NotifyStored(ATarget, ATime, mKnown, mChanges);
end;

procedure TAtlasSnapshotService.Store(const ATarget: TAtlasSnapshotTarget);
var
  mTime: TDateTime;
begin
  mTime := Now;
  // Ein Fehler beim Merken zeigt sich beim nächsten Vergleich; wer auf die Änderungen wartet, erfährt „unbekannt“.
  if not FServices.Run(Arguments(ATarget, 'store', ''),
    procedure(AAnswer: string)
    begin
      StoreAnswered(ATarget, mTime, AAnswer);
    end) then
  begin
    NotifyStored(ATarget, mTime, False, nil);
  end;
end;

procedure TAtlasSnapshotService.CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mTarget: TAtlasSnapshotTarget;
begin
  if AProject.Background or (AProject.RequestedBy <> '') or not (AProject.Kind in [TAtlasCompileKind.Make,
    TAtlasCompileKind.Build]) or (FServices.Keep() <= 0) then
  begin
    Exit;
  end;
  mTarget.Project := AProject.FileName;
  mTarget.Configuration := AProject.Configuration;
  mTarget.Platform := AProject.Platform;
  if ASucceeded then
  begin
    FErrors := nil;
    FErrorProject := '';
    Store(mTarget);
  end
  else
  begin
    FErrors := TAtlasSnapshotAnswers.ErrorFiles(AMessages);
    FErrorProject := AProject.FileName;
    Query(mTarget, False);
  end;
end;

procedure TAtlasSnapshotService.Query(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean);
begin
  if not FServices.Run(Arguments(ATarget, 'changes', ''),
    procedure(AAnswer: string)
    begin
      QueryAnswered(ATarget, AInteractive, AAnswer);
    end) and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.ServerUnavailable));
  end;
end;

procedure TAtlasSnapshotService.QueryAnswered(const ATarget: TAtlasSnapshotTarget; AInteractive: Boolean;
  const AAnswer: string);
var
  mRoot: TJSONObject;
  mChanges: TArray<TAtlasSnapshotChange>;
  mKnown, mPending: Boolean;
  mTime: string;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    if AInteractive then
    begin
      FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.AnswerInvalid));
    end;
    Exit;
  end;
  try
    mKnown := TJsonRead.Flag(mRoot, 'known');
    mPending := TJsonRead.Flag(mRoot, 'pending');
    mTime := TJsonRead.Text(mRoot, 'time');
    mChanges := TAtlasSnapshotAnswers.ReadChanges(mRoot, ErrorsOf(ATarget.Project));
  finally
    mRoot.Free;
  end;
  if mPending and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.Pending));
  end
  else if not mKnown and AInteractive then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.NothingStored));
  end
  else if mKnown and not mPending then
  begin
    Report(mChanges, AInteractive, ATarget, mTime);
  end;
end;

procedure TAtlasSnapshotService.Report(const AChanges: TArray<TAtlasSnapshotChange>; AInteractive: Boolean;
  const ATarget: TAtlasSnapshotTarget; const ATime: string);
begin
  if Length(AChanges) = 0 then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.NoChange));
  end
  else if AInteractive then
  begin
    Offer(AChanges, ATarget, ATime);
  end
  else
  begin
    FServices.Message(TAtlasSnapshotMessages.Fmt(TAtlasSnapshotMessageId.Summary,
      [Length(AChanges), TAtlasSnapshotAnswers.Summary(AChanges, cShownInMessage)]));
  end;
end;

procedure TAtlasSnapshotService.Offer(const AChanges: TArray<TAtlasSnapshotChange>;
  const ATarget: TAtlasSnapshotTarget; const ATime: string);
begin
  // Die Frage ist modal: nicht im Rückruf des Servers, sondern danach im Hauptthread.
  FServices.Defer(
    procedure
    var
      mFile: string;
      mChange: TAtlasSnapshotChange;
    begin
      mFile := FServices.Choose(AChanges, ATime);
      for mChange in AChanges do
      begin
        if (mFile <> '') and TPathKeys.Same(mChange.FileName, mFile) then
        begin
          Compare(mChange, ATarget);
          Break;
        end;
      end;
    end);
end;

procedure TAtlasSnapshotService.Compare(const AChange: TAtlasSnapshotChange; const ATarget: TAtlasSnapshotTarget);
var
  mCurrent: string;
begin
  mCurrent := '';
  if AChange.Kind = TAtlasSnapshotKind.Added then
  begin
    mCurrent := FServices.CurrentText(AChange.FileName);
    FServices.ShowDiff(AChange.FileName, '', mCurrent);
    Exit;
  end;
  if not FServices.Run(Arguments(ATarget, 'file', AChange.FileName),
    procedure(AAnswer: string)
    begin
      OldAnswered(AChange, AAnswer);
    end) then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.ServerUnavailable));
  end;
end;

procedure TAtlasSnapshotService.OldAnswered(const AChange: TAtlasSnapshotChange; const AAnswer: string);
var
  mRoot: TJSONObject;
  mFound: Boolean;
  mOld: string;
begin
  mRoot := TJsonRead.ParseObject(AAnswer);
  if mRoot = nil then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.AnswerInvalid));
    Exit;
  end;
  try
    mFound := TJsonRead.Flag(mRoot, 'found');
    mOld := TJsonRead.Text(mRoot, 'text');
  finally
    mRoot.Free;
  end;
  if mFound then
  begin
    FServices.ShowDiff(AChange.FileName, mOld, FServices.CurrentText(AChange.FileName));
  end
  else
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.NoOldContent));
  end;
end;

procedure TAtlasSnapshotService.Show;
var
  mTarget: TAtlasSnapshotTarget;
begin
  mTarget := FServices.Active();
  if mTarget.Project = '' then
  begin
    FServices.Message(TAtlasSnapshotMessages.Text(TAtlasSnapshotMessageId.NoProject));
    Exit;
  end;
  Query(mTarget, True);
end;

end.
