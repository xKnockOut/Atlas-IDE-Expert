/// <summary>Zählung der Befehlsnutzung und Zustand der Tipps für die Module.</summary>
/// <remarks>
/// IAtlasCommandUsage (Atlas.IDE.Base.Foundation.CommandUsage) über die Zählung der Sitzung, die das Hosting der
/// Befehle hält; die Shell reicht sie als TAtlasCommandUsageHooks herein. Abschnitte gehen auch ohne laufende Zählung,
/// dann über deren Dateien. Erzeugt nur die Kompositionswurzel
/// (Atlas.IDE.Base.Shell.Composition.NavigationContracts).</remarks>
unit Atlas.IDE.Base.Adapters.CommandUsage;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Usage,
  Atlas.IDE.Base.Foundation.CommandUsage;

type
  /// <summary>Taste der Atlas-Funktion AId ohne Befehl der Palette; False, wenn AId keine ist.</summary>
  TAtlasKeyOnlyTextFunc = reference to function(const AId: string; out AKeyText: string): Boolean;

  /// <summary>Zählung der Sitzung; alle Felder sind gesetzt.</summary>
  TAtlasCommandUsageHooks = record
    /// <summary>Laufende Zählung; nil vor dem Laden und im Minimalmodus.</summary>
    Usage: TFunc<TAtlasCommandUsage>;
    /// <summary>Laufende Zählung sofort speichern.</summary>
    SaveNow: TProc;
    /// <summary>Laufende Zählung gesammelt nach kurzer Zeit speichern.</summary>
    SaveLater: TProc;
    /// <summary>Zähler auf null, mit und ohne laufende Zählung.</summary>
    ResetCounts: TProc;
    KeyOnlyText: TAtlasKeyOnlyTextFunc;
    /// <summary>Ordner mit tips.json; '' ohne Datei oder ohne laufende Zählung.</summary>
    TipsFolder: TFunc<string>;
    /// <summary>Pfad von shortcut-tips.json.</summary>
    TipsFile: TFunc<string>;
    /// <summary>Pfad von usage.json.</summary>
    UsageFile: TFunc<string>;
  end;

  TAtlasIdeCommandUsageAccess = class(TInterfacedObject, IAtlasCommandUsage)
  private
    FHooks: TAtlasCommandUsageHooks;
    /// <summary>Zählung aus den Dateien; gehört dem Aufrufer.</summary>
    function LoadFiles: TAtlasCommandUsage;
  public
    /// <summary>Umsetzung über die Aufrufe AHooks.</summary>
    constructor Create(const AHooks: TAtlasCommandUsageHooks);
    /// <inheritdoc/>
    function Available: Boolean;
    /// <inheritdoc/>
    function UsesOf(const AId: string; out ALastUsed: TDateTime): Integer;
    /// <inheritdoc/>
    function Section(const AName: string): string;
    /// <inheritdoc/>
    procedure SetSection(const AName, AJson: string; ANow: Boolean);
    /// <inheritdoc/>
    procedure ResetCounts;
    /// <inheritdoc/>
    function KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
    /// <inheritdoc/>
    function TipsFolder: string;
  end;

implementation

{ TAtlasIdeCommandUsageAccess }

constructor TAtlasIdeCommandUsageAccess.Create(const AHooks: TAtlasCommandUsageHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasIdeCommandUsageAccess.LoadFiles: TAtlasCommandUsage;
begin
  Result := TAtlasCommandUsage.Create;
  try
    Result.LoadFromFiles(FHooks.TipsFile(), FHooks.UsageFile());
  except
    Result.Free;
    raise;
  end;
end;

function TAtlasIdeCommandUsageAccess.Available: Boolean;
begin
  Result := FHooks.Usage() <> nil;
end;

function TAtlasIdeCommandUsageAccess.UsesOf(const AId: string; out ALastUsed: TDateTime): Integer;
var
  mUsage: TAtlasCommandUsage;
  mEntry: TAtlasCommandUsageEntry;
begin
  Result := 0;
  ALastUsed := 0;
  mUsage := FHooks.Usage();
  if mUsage <> nil then
  begin
    mEntry := mUsage.Entry(AId);
    Result := mEntry.Total;
    ALastUsed := mEntry.LastUsed;
  end;
end;

function TAtlasIdeCommandUsageAccess.Section(const AName: string): string;
var
  mUsage: TAtlasCommandUsage;
begin
  mUsage := FHooks.Usage();
  if mUsage <> nil then
  begin
    Exit(mUsage.Section(AName));
  end;
  mUsage := LoadFiles;
  try
    Result := mUsage.Section(AName);
  finally
    mUsage.Free;
  end;
end;

procedure TAtlasIdeCommandUsageAccess.SetSection(const AName, AJson: string; ANow: Boolean);
var
  mUsage: TAtlasCommandUsage;
begin
  mUsage := FHooks.Usage();
  if mUsage <> nil then
  begin
    mUsage.SetSection(AName, AJson);
    if ANow then
    begin
      FHooks.SaveNow();
    end
    else
    begin
      FHooks.SaveLater();
    end;
    Exit;
  end;
  mUsage := LoadFiles;
  try
    mUsage.SetSection(AName, AJson);
    mUsage.SaveToFiles(FHooks.TipsFile(), FHooks.UsageFile());
  finally
    mUsage.Free;
  end;
end;

procedure TAtlasIdeCommandUsageAccess.ResetCounts;
begin
  FHooks.ResetCounts();
end;

function TAtlasIdeCommandUsageAccess.KeyOnlyText(const AId: string; out AKeyText: string): Boolean;
begin
  Result := FHooks.KeyOnlyText(AId, AKeyText);
end;

function TAtlasIdeCommandUsageAccess.TipsFolder: string;
begin
  Result := FHooks.TipsFolder();
end;

end.
