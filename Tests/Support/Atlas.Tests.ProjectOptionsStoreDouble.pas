unit Atlas.Tests.ProjectOptionsStoreDouble;

// Projektoptionen bearbeiten (#3875): Schreibvertrag als Wörterbuch für die Tests. Schlüssel
// „Projekt|Ebene|Option“, Ebene „Basis“, „Konfiguration“ oder „Konfiguration|Plattform“; der wirksame Wert erbt
// Plattform › Konfiguration › Basis. Jeder Schreibaufruf landet in Calls („write|Release|Win32|Option|Wert“).

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Build.ProjectOptions.Contract;

type
  TAtlasProjectOptionsStoreDouble = class
  strict private
    FValues: TDictionary<string, string>;
    FSites: TList<string>;
    FCalls: TList<string>;
    FSaveCount: Integer;
    FSaved: TList<string>;
    FFail: Boolean;
    class function LevelKey(const ASite: TAtlasProjectOptionSite): string; static;
    class function CallSite(const ASite: TAtlasProjectOptionSite): string; static;
  public
    constructor Create;
    destructor Destroy; override;
    class function Site(const AProject, AConfig, APlatform: string): TAtlasProjectOptionSite; static;
    class function BaseSite(const AProject: string): TAtlasProjectOptionSite; static;
    /// <summary>Ebene als vorhanden melden.</summary>
    procedure AddSite(const ASite: TAtlasProjectOptionSite);
    /// <summary>Eigenen Wert vorbelegen, ohne Aufruf zu protokollieren.</summary>
    procedure Put(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string);
    function HasSite(const ASite: TAtlasProjectOptionSite): Boolean;
    function OwnValue(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean;
    function Effective(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean;
    function WriteValue(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string): Boolean;
    function RemoveValue(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean;
    function SaveProject(const AProject: string): Boolean;
    /// <summary>Alle eigenen Werte sortiert, „Schlüssel=Wert“ je Zeile.</summary>
    function Snapshot: string;
    /// <summary>Aufrufe durch Komma getrennt.</summary>
    function CallsText: string;
    function Store: TAtlasProjectOptionsStore;
    property SaveCount: Integer read FSaveCount;
    property Saved: TList<string> read FSaved;
    /// <summary>Schreiben, Entfernen und Speichern scheitern (protokolliert wird trotzdem).</summary>
    property Fail: Boolean read FFail write FFail;
  end;

implementation

{ TAtlasProjectOptionsStoreDouble }

constructor TAtlasProjectOptionsStoreDouble.Create;
begin
  inherited Create;
  FValues := TDictionary<string, string>.Create;
  FSites := TList<string>.Create;
  FCalls := TList<string>.Create;
  FSaved := TList<string>.Create;
end;

destructor TAtlasProjectOptionsStoreDouble.Destroy;
begin
  FSaved.Free;
  FCalls.Free;
  FSites.Free;
  FValues.Free;
  inherited Destroy;
end;

class function TAtlasProjectOptionsStoreDouble.Site(const AProject, AConfig,
  APlatform: string): TAtlasProjectOptionSite;
begin
  Result := Default(TAtlasProjectOptionSite);
  Result.Project := AProject;
  Result.Config := AConfig;
  Result.Platform := APlatform;
end;

class function TAtlasProjectOptionsStoreDouble.BaseSite(const AProject: string): TAtlasProjectOptionSite;
begin
  Result := Default(TAtlasProjectOptionSite);
  Result.Project := AProject;
  Result.IsBase := True;
end;

class function TAtlasProjectOptionsStoreDouble.LevelKey(const ASite: TAtlasProjectOptionSite): string;
begin
  Result := ASite.Project + '|' + CallSite(ASite);
end;

class function TAtlasProjectOptionsStoreDouble.CallSite(const ASite: TAtlasProjectOptionSite): string;
begin
  Result := 'Base|';
  if not ASite.IsBase then
  begin
    Result := ASite.Config + '|' + ASite.Platform;
  end;
end;

procedure TAtlasProjectOptionsStoreDouble.AddSite(const ASite: TAtlasProjectOptionSite);
begin
  FSites.Add(LevelKey(ASite));
end;

procedure TAtlasProjectOptionsStoreDouble.Put(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string);
begin
  FValues.AddOrSetValue(LevelKey(ASite) + '|' + AOption, AValue);
end;

function TAtlasProjectOptionsStoreDouble.HasSite(const ASite: TAtlasProjectOptionSite): Boolean;
begin
  Result := FSites.Contains(LevelKey(ASite));
end;

function TAtlasProjectOptionsStoreDouble.OwnValue(const ASite: TAtlasProjectOptionSite; const AOption: string;
  out AValue: string): Boolean;
var
  mValue: string;
begin
  AValue := '';
  Result := FValues.TryGetValue(LevelKey(ASite) + '|' + AOption, mValue);
  if Result then
  begin
    AValue := mValue;
  end;
end;

function TAtlasProjectOptionsStoreDouble.Effective(const ASite: TAtlasProjectOptionSite; const AOption: string;
  out AValue: string): Boolean;
begin
  AValue := '';
  Result := HasSite(ASite);
  if not Result then
  begin
    Exit;
  end;
  if OwnValue(ASite, AOption, AValue) then
  begin
    Exit;
  end;
  if (not ASite.IsBase) and (ASite.Platform <> '')
    and OwnValue(Site(ASite.Project, ASite.Config, ''), AOption, AValue) then
  begin
    Exit;
  end;
  if not ASite.IsBase then
  begin
    OwnValue(BaseSite(ASite.Project), AOption, AValue);
  end;
end;

function TAtlasProjectOptionsStoreDouble.WriteValue(const ASite: TAtlasProjectOptionSite;
  const AOption, AValue: string): Boolean;
begin
  FCalls.Add('write|' + CallSite(ASite) + '|' + AOption + '|' + AValue);
  Result := not FFail;
  if Result then
  begin
    Put(ASite, AOption, AValue);
  end;
end;

function TAtlasProjectOptionsStoreDouble.RemoveValue(const ASite: TAtlasProjectOptionSite;
  const AOption: string): Boolean;
begin
  FCalls.Add('remove|' + CallSite(ASite) + '|' + AOption);
  Result := not FFail;
  if Result then
  begin
    FValues.Remove(LevelKey(ASite) + '|' + AOption);
  end;
end;

function TAtlasProjectOptionsStoreDouble.SaveProject(const AProject: string): Boolean;
begin
  Result := not FFail;
  if Result then
  begin
    Inc(FSaveCount);
    FSaved.Add(AProject);
  end;
end;

function TAtlasProjectOptionsStoreDouble.Snapshot: string;
var
  mLines: TArray<string>;
  mPair: TPair<string, string>;
begin
  mLines := nil;
  for mPair in FValues do
  begin
    mLines := mLines + [mPair.Key + '=' + mPair.Value];
  end;
  TArray.Sort<string>(mLines);
  Result := string.Join(#13#10, mLines);
end;

function TAtlasProjectOptionsStoreDouble.CallsText: string;
begin
  Result := string.Join(',', FCalls.ToArray);
end;

/// <summary>Methodenreferenzen in eigener Routine bauen (Leckfalle: gemeinsamer Rahmen).</summary>
function BuildStore(ADouble: TAtlasProjectOptionsStoreDouble): TAtlasProjectOptionsStore;
begin
  Result := Default(TAtlasProjectOptionsStore);
  Result.HasSite :=
    function(const ASite: TAtlasProjectOptionSite): Boolean
    begin
      Result := ADouble.HasSite(ASite);
    end;
  Result.OwnValue :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean
    begin
      Result := ADouble.OwnValue(ASite, AOption, AValue);
    end;
  Result.Effective :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string; out AValue: string): Boolean
    begin
      Result := ADouble.Effective(ASite, AOption, AValue);
    end;
  Result.Write :=
    function(const ASite: TAtlasProjectOptionSite; const AOption, AValue: string): Boolean
    begin
      Result := ADouble.WriteValue(ASite, AOption, AValue);
    end;
  Result.Remove :=
    function(const ASite: TAtlasProjectOptionSite; const AOption: string): Boolean
    begin
      Result := ADouble.RemoveValue(ASite, AOption);
    end;
  Result.Save :=
    function(const AProject: string): Boolean
    begin
      Result := ADouble.SaveProject(AProject);
    end;
end;

function TAtlasProjectOptionsStoreDouble.Store: TAtlasProjectOptionsStore;
begin
  Result := BuildStore(Self);
end;

end.
