/// <summary>Extern geänderte Dateien, ohne Open Tools API: Änderungen bündeln und je Datei entscheiden, was
/// geschieht.</summary>
/// <remarks>
/// Extern geänderte Dateien (#536), ohne Open Tools API: Die IDE-Schicht
/// meldet regelmäßig die offenen Dateien mit Zeitstempel auf der Platte und
/// ob ihr Puffer ungespeicherte Änderungen hat. Änderungen werden gebündelt:
/// Erst wenn 500 ms lang keine weitere dazukam, gilt der Vorgang als fertig
/// (git checkout ändert viele Dateien kurz nacheinander).
/// Entscheidung je Datei: ohne eigene Änderungen still neu laden, mit eigenen
/// Änderungen nicht anfassen (die IDE fragt), gelöscht nur melden.
/// Der erste Blick auf eine Datei merkt sich nur ihren Stand.
/// Protokollzeilen nie für die Datei, in die das Protokoll selbst schreibt: Ist das Diagnoseprotokoll im
/// Editor offen, wäre jede Zeile eine neue Änderung und meldete sich im Sekundentakt selbst.
/// </remarks>
unit Atlas.Plugin.Files.ExternalChanges;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  System.Generics.Collections;

type
  TAtlasObservedFile = record
    FileName: string;
    Exists: Boolean;
    /// <summary>Zeitstempel auf der Platte (beliebige Einheit, nur Vergleich).</summary>
    Stamp: Int64;
    /// <summary>Puffer mit ungespeicherten Änderungen.</summary>
    Modified: Boolean;
    /// <summary>Stand der Datei AFileName: vorhanden nach AExists, Zeitstempel AStamp, ungespeichert geändert nach
    /// AModified.</summary>
    class function Create(const AFileName: string; AExists: Boolean; AStamp: Int64;
      AModified: Boolean): TAtlasObservedFile; static;
  end;

  TAtlasReloadAction = (Reload, KeepModified, Deleted);

  TAtlasReloadDecision = record
    FileName: string;
    Action: TAtlasReloadAction;
  end;

  TAtlasExternalChanges = class
  public const
    cQuietMs = 500;
  private type
    TKnown = record
      Exists: Boolean;
      /// <summary>War schon einmal auf der Platte, auch wenn sie gerade fehlt.</summary>
      OnDisk: Boolean;
      Stamp: Int64;
    end;
  private
    FKnown: TDictionary<string, TKnown>;
    FPending: TDictionary<string, TAtlasObservedFile>;
    FLastChange: Int64;
  public
    /// <summary>Ohne bekannte Dateien und ohne ausstehende Änderungen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Aktueller Stand aller offenen Dateien; nicht mehr offene werden vergessen.</summary>
    procedure Observe(const AFiles: TArray<TAtlasObservedFile>; ANowMs: Int64);
    /// <summary>Ein Vorgang ist fertig: Änderungen liegen vor und seit cQuietMs kam keine dazu.</summary>
    function Due(ANowMs: Int64): Boolean;
    /// <summary>Entscheidungen für den fertigen Vorgang, nach Dateiname sortiert; der neue Stand gilt danach als
    /// bekannt.</summary>
    function TakeBatch: TArray<TAtlasReloadDecision>;
    /// <summary>Text der Entscheidung AAction fürs Protokoll, in der Sprache der Oberfläche.</summary>
    class function ActionText(AAction: TAtlasReloadAction): string; static;
    /// <summary>Entscheidungen fürs Protokoll: alle außer für AReportFile, die Datei, in die das Protokoll schreibt
    /// ('' = keine).</summary>
    class function Reportable(const ADecisions: TArray<TAtlasReloadDecision>;
      const AReportFile: string): TArray<TAtlasReloadDecision>; static;
  end;

implementation

uses
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Localization.Language;

const
  cTexts: array[TAtlasReloadAction] of TAtlasUiText = (
    (De: 'neu laden'; En: 'reload'),
    (De: 'ungespeicherte Änderungen, behalten'; En: 'unsaved changes, kept'),
    (De: 'gelöscht'; En: 'deleted'));

{ TAtlasObservedFile }

class function TAtlasObservedFile.Create(const AFileName: string; AExists: Boolean; AStamp: Int64;
  AModified: Boolean): TAtlasObservedFile;
begin
  Result.FileName := AFileName;
  Result.Exists := AExists;
  Result.Stamp := AStamp;
  Result.Modified := AModified;
end;

{ TAtlasExternalChanges }

constructor TAtlasExternalChanges.Create;
begin
  inherited Create;
  FKnown := TDictionary<string, TKnown>.Create;
  FPending := TDictionary<string, TAtlasObservedFile>.Create;
end;

destructor TAtlasExternalChanges.Destroy;
begin
  FPending.Free;
  FKnown.Free;
  inherited;
end;

procedure TAtlasExternalChanges.Observe(const AFiles: TArray<TAtlasObservedFile>; ANowMs: Int64);
var
  mObserved: TAtlasObservedFile;
  mKnown: TKnown;
  mOpen: TDictionary<string, Boolean>;
  mKey: string;
  mPending: TAtlasObservedFile;
begin
  mOpen := TDictionary<string, Boolean>.Create;
  try
    for mObserved in AFiles do
    begin
      mKey := TPathKeys.KeyOf(mObserved.FileName);
      mOpen.AddOrSetValue(mKey, True);
      if not FKnown.TryGetValue(mKey, mKnown) then
      begin
        // Neu geöffnet bzw. neue Datei ohne Platte: nur merken.
        mKnown.Exists := mObserved.Exists;
        mKnown.OnDisk := mObserved.Exists;
        mKnown.Stamp := mObserved.Stamp;
        FKnown.Add(mKey, mKnown);
        Continue;
      end;
      if (mKnown.Exists = mObserved.Exists) and (mKnown.Stamp = mObserved.Stamp) then
      begin
        FPending.Remove(mKey);
        Continue;
      end;
      // Noch nie auf der Platte gewesen (neue Unit): erstes Speichern ist keine externe Änderung.
      if not mKnown.OnDisk then
      begin
        mKnown.Exists := mObserved.Exists;
        mKnown.OnDisk := mObserved.Exists;
        mKnown.Stamp := mObserved.Stamp;
        FKnown[mKey] := mKnown;
        Continue;
      end;
      if not FPending.TryGetValue(mKey, mPending) or (mPending.Stamp <> mObserved.Stamp) or
        (mPending.Exists <> mObserved.Exists) then
      begin
        FLastChange := ANowMs;
      end;
      FPending.AddOrSetValue(mKey, mObserved);
    end;
    for mKey in FKnown.Keys.ToArray do
    begin
      if not mOpen.ContainsKey(mKey) then
      begin
        FKnown.Remove(mKey);
        FPending.Remove(mKey);
      end;
    end;
  finally
    mOpen.Free;
  end;
end;

function TAtlasExternalChanges.Due(ANowMs: Int64): Boolean;
begin
  Result := (FPending.Count > 0) and (ANowMs - FLastChange >= cQuietMs);
end;

function TAtlasExternalChanges.TakeBatch: TArray<TAtlasReloadDecision>;
var
  mObserved: TAtlasObservedFile;
  mKnown: TKnown;
  mDecision: TAtlasReloadDecision;
  mList: TList<TAtlasReloadDecision>;
begin
  mList := TList<TAtlasReloadDecision>.Create;
  try
    for mObserved in FPending.Values do
    begin
      mDecision.FileName := mObserved.FileName;
      if not mObserved.Exists then
      begin
        mDecision.Action := TAtlasReloadAction.Deleted;
      end
      else if mObserved.Modified then
      begin
        mDecision.Action := TAtlasReloadAction.KeepModified;
      end
      else
      begin
        mDecision.Action := TAtlasReloadAction.Reload;
      end;
      mList.Add(mDecision);
      mKnown.Exists := mObserved.Exists;
      mKnown.OnDisk := True;
      mKnown.Stamp := mObserved.Stamp;
      FKnown[TPathKeys.KeyOf(mObserved.FileName)] := mKnown;
    end;
    FPending.Clear;
    mList.Sort(TComparer<TAtlasReloadDecision>.Construct(
      function(const A, B: TAtlasReloadDecision): Integer
      begin
        Result := CompareText(A.FileName, B.FileName);
      end));
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

class function TAtlasExternalChanges.ActionText(AAction: TAtlasReloadAction): string;
begin
  Result := cTexts[AAction].Text;
end;

class function TAtlasExternalChanges.Reportable(const ADecisions: TArray<TAtlasReloadDecision>;
  const AReportFile: string): TArray<TAtlasReloadDecision>;
var
  mDecision: TAtlasReloadDecision;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ADecisions));
  mCount := 0;
  for mDecision in ADecisions do
  begin
    if (AReportFile <> '') and TPathKeys.Same(ExpandFileName(mDecision.FileName), ExpandFileName(AReportFile)) then
    begin
      Continue;
    end;
    Result[mCount] := mDecision;
    Inc(mCount);
  end;
  SetLength(Result, mCount);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Plugin.Files.ExternalChanges', cTexts);

end.
