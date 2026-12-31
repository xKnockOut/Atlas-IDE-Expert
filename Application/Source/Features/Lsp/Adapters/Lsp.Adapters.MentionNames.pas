/// <summary>Befehl atlas.server.mentionNames (#2139): welche Namen aus Issue-Texten Units, Typen oder Methoden der
/// geladenen Projekte sind.</summary>
/// <remarks>
/// Das Plugin sammelt aus den offenen Issues alles, was wie ein Unit-Name, eine Klasse oder „TKlasse.Methode“ aussieht,
/// und fragt hier einmal für alle nach. Es zählen nur Units der Projekte, keine Bibliotheken: Ein Issue, das
/// TStringList nennt, meint keine Unit des Projekts. Argument:
///   [{"project": Pfad oder URI der .dproj, "names": [Name, …]}]
/// project ist das aktive Projekt. Alle geladenen Projekte teilen sich einen Index; steht ein Name in mehreren, zählt
/// die Unit dieses Projekts, die anderen füllen nur Lücken. Ohne project (älteres Plugin) zählt die zuerst eingelesene.
/// Antwort:
///   {"complete": Boolean, "units": [{"name": Name, "file": Pfad}, …],
///    "symbols": [{"name": Name, "unit": Unit, "file": Pfad der Unit, "kind": "type" oder "method"}, …]}
/// complete ist False, solange kein Projekt geladen ist, ein Index noch aufgebaut wird oder das gefragte Projekt fehlt
/// (die Projektgruppe hat gerade gewechselt) bzw. zurückgestellt ist (index.projectGroup aus, noch keine Datei offen);
/// das Plugin fragt dann später noch einmal. Mit file liest das Plugin den Stand, den ein Permalink meint, und erkennt
/// gleichnamige Units anderswo; kind trennt „TOuter.TInner“ (Typ) von „TKlasse.Methode“.
/// units und symbols nennen die Schreibweise aus dem Quelltext. Ein Symbol, das in mehreren Units steht, fehlt: Es ließe
/// sich keiner Unit zuordnen.</remarks>
unit Lsp.Adapters.MentionNames;

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Was die Suche von einem Arbeitsbereich des Servers braucht.</summary>
  TLspMentionWorkspace = record
    /// <summary>Projektdatei; '' = keine bzw. sie wird noch gesucht.</summary>
    Project: string;
    /// <summary>Quelltexte des Projekts und Units seiner Suchpfade.</summary>
    Files: TArray<string>;
    /// <summary>Das Projekt steht im Index oder kommt gerade hinein; False: Der Server hat es zurückgestellt.</summary>
    Indexed: Boolean;
    /// <summary>Hier lädt nichts mehr.</summary>
    Ready: Boolean;
  end;

  /// <summary>Liefert den gemeinsamen Index (nil ohne Projekt) und die Arbeitsbereiche des Servers.</summary>
  TLspMentionSource = reference to procedure(out AIndex: ISymbolIndex; out AWorkspaces: TArray<TLspMentionWorkspace>);

  /// <summary>Löst Namen aus Issue-Texten gegen den Index der Projekte auf.</summary>
  TLspMentionNames = class(TInterfacedObject, IServerCommandFeature)
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.mentionNames';
    /// <summary>Höchstens so viele Namen je Anfrage; weitere bleiben unbeantwortet.</summary>
    cMaxNames = 50000;
  private
    FSource: TLspMentionSource;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>ASource liefert je Anfrage Index und Arbeitsbereiche.</summary>
    constructor Create(const ASource: TLspMentionSource);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben aus dem gemeinsamen Index AIndex der Arbeitsbereiche AWorkspaces; nil
    /// ohne Projekt. Der Aufrufer übernimmt das Objekt.</summary>
    class function Run(const AArguments: TJSONArray; const AIndex: ISymbolIndex;
      const AWorkspaces: TArray<TLspMentionWorkspace>): TJSONObject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Projects.Paths;

const
  /// <summary>Arten, die als Name ohne Punkt zählen; einzelne Routinen und Werte kämen auch in Prosa vor.</summary>
  cTypeKinds = [TIndexSymbolKind.ClassType, TIndexSymbolKind.ObjectType, TIndexSymbolKind.RecordType,
    TIndexSymbolKind.InterfaceType, TIndexSymbolKind.HelperType, TIndexSymbolKind.EnumType,
    TIndexSymbolKind.TypeAlias];
  /// <summary>Arten, die als „TKlasse.Methode“ zählen.</summary>
  cMethodKinds = [TIndexSymbolKind.Method, TIndexSymbolKind.Constructor_];
  /// <summary>„kind“ eines Typs und einer Methode.</summary>
  cKindNames: array[Boolean] of string = ('type', 'method');

type
  /// <summary>Welche Dateien zum gefragten Projekt gehören.</summary>
  TProjectScope = class
  strict private
    /// <summary>Projektdatei; '' = alle Projekte zählen gleich.</summary>
    FProject: string;
    /// <summary>Dateien des Projekts in Großschreibung.</summary>
    FOwn: TDictionary<string, Boolean>;
    /// <summary>Dateien der anderen Projekte in Großschreibung.</summary>
    FOthers: TDictionary<string, Boolean>;
    /// <summary>Ordner der Projektdatei mit Trenner am Ende.</summary>
    FFolder: string;
    /// <summary>Alle Arbeitsbereiche sind fertig, und mindestens einer hat ein Projekt.</summary>
    FReady: Boolean;
    /// <summary>Das gefragte Projekt ist geladen und nicht zurückgestellt.</summary>
    FIndexed: Boolean;
    /// <summary>Nimmt den Arbeitsbereich AWorkspace auf.</summary>
    procedure Add(const AWorkspace: TLspMentionWorkspace);
  public
    /// <summary>Dateien des Projekts AProject unter AWorkspaces.</summary>
    constructor Create(const AProject: string; const AWorkspaces: TArray<TLspMentionWorkspace>);
    /// <summary>Gibt die Listen frei.</summary>
    destructor Destroy; override;
    /// <summary>Gehört AFileName zum gefragten Projekt? Dazu zählt auch eine Unit in seinem Ordner, die es nur über
    /// uses findet, wenn kein anderes Projekt sie einträgt.</summary>
    function Owns(const AFileName: string): Boolean;
    /// <summary>Ist die Antwort für das gefragte Projekt vollständig?</summary>
    function Complete: Boolean;
  end;

  /// <summary>Sammelt die Treffer einer Anfrage.</summary>
  TNameResolver = class
  strict private
    /// <summary>Gemeinsamer Index der Projekte; nil ohne.</summary>
    FIndex: ISymbolIndex;
    /// <summary>Das gefragte Projekt; gehört dem Aufrufer.</summary>
    FScope: TProjectScope;
    /// <summary>Units des gefragten Projekts nach Namen in Großschreibung.</summary>
    FOwnUnits: TDictionary<string, TUnitIndex>;
    /// <summary>Schon beantwortete Namen in Kleinschreibung.</summary>
    FSeen: TDictionary<string, Boolean>;
    /// <summary>Gefundene Units.</summary>
    FUnits: TJSONArray;
    /// <summary>Gefundene Symbole.</summary>
    FSymbols: TJSONArray;
    /// <summary>Füllt FOwnUnits; zwei gleichnamige des Projekts: die mit dem kleineren Pfad.</summary>
    procedure CollectOwnUnits;
    /// <summary>ALocation ist ein Typ oder eine Methode namens AName.</summary>
    function Fits(const ALocation: TSymbolLocation; const AName: string): Boolean;
    /// <summary>Die Projekt-Unit namens AName: die des gefragten Projekts, sonst die zuerst eingelesene.</summary>
    function FindUnit(const AName: string; out AUnit: TUnitIndex): Boolean;
    /// <summary>Die Unit AUnit zur Fundstelle ALocation; False, wenn ihr Name für eine andere Datei steht.</summary>
    function UnitAt(const ALocation: TSymbolLocation; out AUnit: TUnitIndex): Boolean;
    /// <summary>Das Symbol AName unter ALocations und seine Unit AUnit, wenn genau eine Projekt-Unit es enthält;
    /// AOwnOnly: nur Units des gefragten Projekts.</summary>
    function FindAmong(const ALocations: TArray<TSymbolLocation>; const AName: string; AOwnOnly: Boolean;
      out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
    /// <summary>Das Symbol AName (Typ oder „Typ.Methode“) in seiner Schreibweise und seine Unit AUnit, wenn es im
    /// gefragten Projekt oder sonst in allen eindeutig ist.</summary>
    function FindSymbol(const AName: string; out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
  public
    /// <summary>Sammler über AIndex für das Projekt von AScope, der in AUnits und ASymbols schreibt.</summary>
    constructor Create(const AIndex: ISymbolIndex; AScope: TProjectScope; AUnits, ASymbols: TJSONArray);
    /// <summary>Gibt die Merklisten frei.</summary>
    destructor Destroy; override;
    /// <summary>Löst AName auf; Wiederholungen zählen einmal.</summary>
    procedure Add(const AName: string);
  end;

{ TProjectScope }

constructor TProjectScope.Create(const AProject: string; const AWorkspaces: TArray<TLspMentionWorkspace>);
var
  mWorkspace: TLspMentionWorkspace;
  mAny: Boolean;
begin
  inherited Create;
  FOwn := TDictionary<string, Boolean>.Create;
  FOthers := TDictionary<string, Boolean>.Create;
  if AProject <> '' then
  begin
    FProject := TProjectPaths.Normalize(TDocumentUris.PathOrSelf(AProject));
    FFolder := TProjectPaths.DirectoryOf(FProject);
  end;
  FReady := True;
  mAny := False;
  for mWorkspace in AWorkspaces do
  begin
    // Auch Arbeitsbereiche ohne Projektdatei zählen: Ihr Projekt wird noch gesucht oder geladen.
    FReady := FReady and mWorkspace.Ready;
    mAny := mAny or (mWorkspace.Project <> '');
    Add(mWorkspace);
  end;
  FReady := FReady and mAny;
end;

destructor TProjectScope.Destroy;
begin
  FOwn.Free;
  FOthers.Free;
  inherited Destroy;
end;

procedure TProjectScope.Add(const AWorkspace: TLspMentionWorkspace);
var
  mFiles: TDictionary<string, Boolean>;
  mFileName: string;
begin
  if FProject = '' then
  begin
    Exit;
  end;
  mFiles := FOthers;
  if TPathKeys.Same(TProjectPaths.Normalize(AWorkspace.Project), FProject) then
  begin
    mFiles := FOwn;
    FIndexed := FIndexed or AWorkspace.Indexed;
  end;
  for mFileName in AWorkspace.Files do
  begin
    mFiles.AddOrSetValue(TPathKeys.KeyOf(mFileName), True);
  end;
end;

function TProjectScope.Owns(const AFileName: string): Boolean;
var
  mKey: string;
begin
  mKey := TPathKeys.KeyOf(AFileName);
  Result := FOwn.ContainsKey(mKey) or
    (TPathKeys.IsInside(AFileName, FFolder) and not FOthers.ContainsKey(mKey));
end;

function TProjectScope.Complete: Boolean;
begin
  Result := FReady and (FIndexed or (FProject = ''));
end;

{ TNameResolver }

constructor TNameResolver.Create(const AIndex: ISymbolIndex; AScope: TProjectScope; AUnits, ASymbols: TJSONArray);
begin
  inherited Create;
  FIndex := AIndex;
  FScope := AScope;
  FUnits := AUnits;
  FSymbols := ASymbols;
  FSeen := TDictionary<string, Boolean>.Create;
  FOwnUnits := TDictionary<string, TUnitIndex>.Create;
  CollectOwnUnits;
end;

destructor TNameResolver.Destroy;
begin
  FOwnUnits.Free;
  FSeen.Free;
  inherited Destroy;
end;

procedure TNameResolver.CollectOwnUnits;
var
  mUnit, mKnown: TUnitIndex;
  mKey: string;
begin
  if FIndex = nil then
  begin
    Exit;
  end;
  for mUnit in FIndex.Units do
  begin
    if not mUnit.Library_ and FScope.Owns(mUnit.FileName) then
    begin
      mKey := AnsiUpperCase(mUnit.UnitName);
      if not FOwnUnits.TryGetValue(mKey, mKnown) or (CompareText(mUnit.FileName, mKnown.FileName) < 0) then
      begin
        FOwnUnits.AddOrSetValue(mKey, mUnit);
      end;
    end;
  end;
end;

function TNameResolver.Fits(const ALocation: TSymbolLocation; const AName: string): Boolean;
begin
  Result := SameText(ALocation.Symbol.QualifiedName, AName) and ((ALocation.Symbol.Kind in cTypeKinds) or
    ((ALocation.Symbol.Container <> '') and (ALocation.Symbol.Kind in cMethodKinds)));
end;

function TNameResolver.FindUnit(const AName: string; out AUnit: TUnitIndex): Boolean;
begin
  // FIndex.FindUnit folgt auch Aliasen (WinTypes); gemeint ist nur der genannte Name.
  Result := FOwnUnits.TryGetValue(AnsiUpperCase(AName), AUnit) or
    (FIndex.FindUnit(AName, AUnit) and not AUnit.Library_ and SameText(AUnit.UnitName, AName));
end;

function TNameResolver.UnitAt(const ALocation: TSymbolLocation; out AUnit: TUnitIndex): Boolean;
begin
  // Gehört der Name zu einer gleichnamigen Unit, führte das Symbol sonst in die falsche Datei.
  Result := FindUnit(ALocation.UnitName, AUnit) and TPathKeys.Same(AUnit.FileName, ALocation.FileName);
end;

function TNameResolver.FindAmong(const ALocations: TArray<TSymbolLocation>; const AName: string; AOwnOnly: Boolean;
  out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
var
  mLocation: TSymbolLocation;
  mUnit: TUnitIndex;
begin
  ASymbol := Default(TIndexSymbol);
  AUnit := Default(TUnitIndex);
  for mLocation in ALocations do
  begin
    if (AOwnOnly and not FScope.Owns(mLocation.FileName)) or not Fits(mLocation, AName) or
      not UnitAt(mLocation, mUnit) then
    begin
      Continue;
    end;
    if (AUnit.UnitName <> '') and not SameText(AUnit.UnitName, mUnit.UnitName) then
    begin
      Exit(False);
    end;
    if AUnit.UnitName = '' then
    begin
      ASymbol := mLocation.Symbol;
      AUnit := mUnit;
    end;
  end;
  Result := AUnit.UnitName <> '';
end;

function TNameResolver.FindSymbol(const AName: string; out ASymbol: TIndexSymbol; out AUnit: TUnitIndex): Boolean;
var
  mLocations: TArray<TSymbolLocation>;
begin
  mLocations := FIndex.FindSymbols(AName.Substring(AName.LastIndexOf('.') + 1));
  Result := FindAmong(mLocations, AName, True, ASymbol, AUnit) or
    FindAmong(mLocations, AName, False, ASymbol, AUnit);
end;

procedure TNameResolver.Add(const AName: string);
var
  mSymbol: TIndexSymbol;
  mUnit: TUnitIndex;
  mEntry: TJSONObject;
begin
  if (FIndex = nil) or (AName = '') or not FSeen.TryAdd(AnsiLowerCase(AName), True) then
  begin
    Exit;
  end;
  if FindUnit(AName, mUnit) then
  begin
    mEntry := TJSONObject.Create;
    mEntry.AddPair('name', mUnit.UnitName);
    mEntry.AddPair('file', mUnit.FileName);
    FUnits.AddElement(mEntry);
  end;
  if FindSymbol(AName, mSymbol, mUnit) then
  begin
    mEntry := TJSONObject.Create;
    mEntry.AddPair('name', mSymbol.QualifiedName);
    mEntry.AddPair('unit', mUnit.UnitName);
    mEntry.AddPair('file', mUnit.FileName);
    mEntry.AddPair('kind', cKindNames[mSymbol.Kind in cMethodKinds]);
    FSymbols.AddElement(mEntry);
  end;
end;

{ TLspMentionNames }

constructor TLspMentionNames.Create(const ASource: TLspMentionSource);
begin
  inherited Create;
  FSource := ASource;
end;

function TLspMentionNames.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mIndex: ISymbolIndex;
  mWorkspaces: TArray<TLspMentionWorkspace>;
begin
  FSource(mIndex, mWorkspaces);
  Result := Run(AArguments, mIndex, mWorkspaces);
end;

procedure TLspMentionNames.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspMentionNames.Run(const AArguments: TJSONArray; const AIndex: ISymbolIndex;
  const AWorkspaces: TArray<TLspMentionWorkspace>): TJSONObject;
var
  mOptions: TJSONObject;
  mUnits, mSymbols: TJSONArray;
  mScope: TProjectScope;
  mResolver: TNameResolver;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mNames := TJsonRead.TrimmedStrings(mOptions, 'names');
  Result := TJSONObject.Create;
  mResolver := nil;
  mScope := TProjectScope.Create(TJsonRead.TrimmedText(mOptions, 'project'), AWorkspaces);
  try
    Result.AddPair('complete', TJSONBool.Create(mScope.Complete));
    mUnits := TJSONArray.Create;
    Result.AddPair('units', mUnits);
    mSymbols := TJSONArray.Create;
    Result.AddPair('symbols', mSymbols);
    mResolver := TNameResolver.Create(AIndex, mScope, mUnits, mSymbols);
    for mIndex := 0 to High(mNames) do
    begin
      if mIndex >= cMaxNames then
      begin
        Break;
      end;
      mResolver.Add(mNames[mIndex]);
    end;
  finally
    mResolver.Free;
    mScope.Free;
  end;
end;

end.
