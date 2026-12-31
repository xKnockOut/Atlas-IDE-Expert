/// <summary>Ablage der Lernzähler der gelernten Vorschläge (#1890): zählen, lesen und nach jeder Änderung
/// speichern.</summary>
/// <remarks>
/// Gezählt wird in Atlas.IDE.Editor.Typing.Internals.LearnedUsage. Eine Datei, die sich nicht lesen ließ, bleibt
/// unangetastet: Die Zähler gelten dann nur bis zum Ende der Sitzung.</remarks>
unit Atlas.IDE.Editor.Typing.Providers.LearnedStore;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.Learned,
  Atlas.IDE.Editor.Typing.Internals.LearnedUsage;

type
  /// <summary>Pfad der Projektgruppe (sonst des Projekts), '' ohne; False, wenn die IDE sie gerade nicht nennt: Dann
  /// gilt die bisherige weiter.</summary>
  TAtlasLearnedGroupFunc = reference to function(out AGroup: string): Boolean;

  /// <summary>Lernzähler mit Datei, Projektgruppe und dem Schalter suggestions.learnFromUsage.</summary>
  TAtlasLearnedStore = class(TInterfacedObject, IAtlasLearnedStore)
  private
    FUsage: TAtlasLearnedUsage;
    FFileName: string;
    /// <summary>FFileName, wenn die Datei nicht überschrieben werden darf, sonst ''.</summary>
    FKept: string;
    FGroupOf: TAtlasLearnedGroupFunc;
    FLearns: TFunc<Boolean>;
    /// <summary>Lernzähler lesen; ohne gültige Datei leer.</summary>
    procedure Load;
    /// <summary>Geänderte Lernzähler schreiben, wenn die Datei geschrieben werden darf.</summary>
    procedure Save;
  public
    /// <summary>Liest die Lernzähler aus AFileName. AGroupOf nennt die Projektgruppe der IDE, ALearns, ob Übernehmen
    /// und Verwerfen zählen.</summary>
    constructor Create(const AFileName: string; const AGroupOf: TAtlasLearnedGroupFunc;
      const ALearns: TFunc<Boolean>);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure UpdateGroup;
    /// <inheritdoc/>
    procedure Accepted(const AId: string);
    /// <inheritdoc/>
    procedure Rejected(const AId: string);
    /// <inheritdoc/>
    function AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
    /// <inheritdoc/>
    procedure SetOff(const AId: string; AOff: Boolean);
    /// <inheritdoc/>
    function IsOff(const AId: string): Boolean;
    /// <inheritdoc/>
    procedure Forget(const AId: string);
    /// <inheritdoc/>
    procedure Counts(const AId: string; out AAccepted, ARejected: Integer);
    /// <summary>Datei der Lernzähler unter %LOCALAPPDATA%\Atlas.</summary>
    class function DefaultFileName: string; static;
    /// <summary>Neue Instanz als Vertrag; Parameter wie bei Create.</summary>
    class function New(const AFileName: string; const AGroupOf: TAtlasLearnedGroupFunc;
      const ALearns: TFunc<Boolean>): IAtlasLearnedStore; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Plugin.Files.DataFile;

const
  cUsageFile = 'learned-suggestions.json';
  cUsageKind = 'Gelernte Vorschläge'; // german-ok Protokoll

{ TAtlasLearnedStore }

constructor TAtlasLearnedStore.Create(const AFileName: string; const AGroupOf: TAtlasLearnedGroupFunc;
  const ALearns: TFunc<Boolean>);
begin
  inherited Create;
  FFileName := AFileName;
  FGroupOf := AGroupOf;
  FLearns := ALearns;
  FUsage := TAtlasLearnedUsage.Create;
  Load;
end;

destructor TAtlasLearnedStore.Destroy;
begin
  FUsage.Free;
  inherited Destroy;
end;

class function TAtlasLearnedStore.New(const AFileName: string; const AGroupOf: TAtlasLearnedGroupFunc;
  const ALearns: TFunc<Boolean>): IAtlasLearnedStore;
begin
  Result := TAtlasLearnedStore.Create(AFileName, AGroupOf, ALearns);
end;

class function TAtlasLearnedStore.DefaultFileName: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cUsageFile);
end;

procedure TAtlasLearnedStore.Load;
begin
  TAtlasDataFile.LoadInto(FFileName, cUsageKind,
    function(const AText: string): Boolean
    begin
      Result := FUsage.FromJson(AText);
    end,
    procedure
    begin
      FUsage.Clear;
    end, FKept);
  FUsage.MarkSaved;
end;

procedure TAtlasLearnedStore.Save;
begin
  if not FUsage.Changed then
  begin
    Exit;
  end;
  try
    if TAtlasDataFile.WriteUnlessKept(FFileName, FKept, FUsage.ToJson) then
    begin
      FUsage.MarkSaved;
    end;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cUsageKind, E);
  end;
end;

procedure TAtlasLearnedStore.UpdateGroup;
var
  mGroup: string;
begin
  if FGroupOf(mGroup) then
  begin
    FUsage.SetGroup(mGroup);
  end;
end;

procedure TAtlasLearnedStore.Accepted(const AId: string);
begin
  if FLearns() then
  begin
    UpdateGroup;
    FUsage.Accepted(AId);
    Save;
  end;
end;

procedure TAtlasLearnedStore.Rejected(const AId: string);
begin
  if FLearns() then
  begin
    UpdateGroup;
    FUsage.Rejected(AId);
    Save;
  end;
end;

function TAtlasLearnedStore.AdjustList(AFromUsage: Boolean): TArray<TAtlasLearnedAdjust>;
begin
  UpdateGroup;
  Result := FUsage.AdjustList(AFromUsage);
end;

procedure TAtlasLearnedStore.SetOff(const AId: string; AOff: Boolean);
begin
  FUsage.SetOff(AId, AOff);
  Save;
end;

function TAtlasLearnedStore.IsOff(const AId: string): Boolean;
begin
  Result := FUsage.IsOff(AId);
end;

procedure TAtlasLearnedStore.Forget(const AId: string);
begin
  FUsage.Forget(AId);
  Save;
end;

procedure TAtlasLearnedStore.Counts(const AId: string; out AAccepted, ARejected: Integer);
begin
  FUsage.Counts(AId, AAccepted, ARejected);
end;

end.
