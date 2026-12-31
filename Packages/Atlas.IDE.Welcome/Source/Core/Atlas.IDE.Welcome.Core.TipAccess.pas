/// <summary>Karte „Atlas entdecken“: Tipps, Beispiele und Zählung aus den Diensten von Base.</summary>
/// <remarks>
/// Liest tips.json einmal, sobald die Zählung der Sitzung läuft, und fragt die Zählung bei jedem Aufruf neu: Vor dem
/// Laden und im Minimalmodus gibt es weder Tipps noch Dateien. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Welcome.Core.TipAccess;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Tips,
  Atlas.IDE.Welcome.Core.TipQueue,
  Atlas.IDE.Base.Foundation.CommandUsage;

type
  /// <summary>Tipps samt Dateien und Zählung; gehört der Karte.</summary>
  TAtlasTipAccess = class
  private
    FUsage: TFunc<IAtlasCommandUsage>;
    FTips: TAtlasTips;
    FLoaded: Boolean;
  public
    /// <summary>AUsage: gemeinsame Zählung von Base, nie nil.</summary>
    constructor Create(const AUsage: TFunc<IAtlasCommandUsage>);
    /// <summary>Gemeinsame Zählung; jedes Mal neu erfragt.</summary>
    function Usage: IAtlasCommandUsage;
    /// <summary>Läuft die Zählung der Sitzung?</summary>
    function Available: Boolean;
    /// <summary>Alle Tipps aus tips.json; leer ohne Zählung.</summary>
    function Tips: TAtlasTips;
    /// <summary>Auskunft über die Aufrufe je Befehl; nil ohne laufende Zählung.</summary>
    function TipUsage: TAtlasTipUsage;
    /// <summary>Datei AName neben tips.json; '' ohne Zählung oder ohne Datei.</summary>
    function TipFile(const AName: string): string;
  end;

implementation

uses
  Atlas.Plugin.Files.DataFile;

{ TAtlasTipAccess }

constructor TAtlasTipAccess.Create(const AUsage: TFunc<IAtlasCommandUsage>);
begin
  inherited Create;
  FUsage := AUsage;
end;

function TAtlasTipAccess.Usage: IAtlasCommandUsage;
begin
  Result := FUsage();
end;

function TAtlasTipAccess.Available: Boolean;
begin
  Result := Usage.Available;
end;

function TAtlasTipAccess.Tips: TAtlasTips;
var
  mUsage: IAtlasCommandUsage;
  mJson, mFolder: string;
begin
  mUsage := Usage;
  if not mUsage.Available then
  begin
    Exit(nil);
  end;
  if not FLoaded then
  begin
    FLoaded := True;
    mFolder := mUsage.TipsFolder;
    if (mFolder <> '') and TAtlasDataFile.TryRead(mFolder + TAtlasTipCatalog.cFileName, mJson) then
    begin
      FTips := TAtlasTipCatalog.Parse(mJson);
    end;
  end;
  Result := FTips;
end;

function TAtlasTipAccess.TipUsage: TAtlasTipUsage;
var
  mUsage: IAtlasCommandUsage;
begin
  Result := nil;
  mUsage := Usage;
  if mUsage.Available then
  begin
    Result :=
      function(const AId: string; out ALastUsed: TDateTime): Integer
      begin
        Result := mUsage.UsesOf(AId, ALastUsed);
      end;
  end;
end;

function TAtlasTipAccess.TipFile(const AName: string): string;
var
  mUsage: IAtlasCommandUsage;
begin
  Result := '';
  mUsage := Usage;
  if mUsage.Available then
  begin
    Result := TAtlasTipCatalog.FileIn(mUsage.TipsFolder, AName);
  end;
  if (Result <> '') and not FileExists(Result) then
  begin
    Result := '';
  end;
end;

end.
