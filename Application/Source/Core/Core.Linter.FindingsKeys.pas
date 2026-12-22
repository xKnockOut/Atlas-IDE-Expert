/// <summary>Schlüssel des Befund-Caches für --check: was eine Unit außer ihrem Text sieht, und der Stand des
/// Projekts.</summary>
/// <remarks>
/// Host-Rolle Core: Schlüssel des Befund-Caches (#3957, Teil 2) aus dem Symbolindex; dieselben Schlüssel nimmt die
/// Zählung der Auflösungsgüte (#3958, Core.IndexResolutionStatus).
/// - UnitKey: Ein Eintrag gilt für die unit-lokalen Regeln, solange gleich sind: der Text der Unit, ihre
///   Formulardatei (.dfm/.fmx), ihre Include-Dateien und für jede Unit ihrer uses-Hülle deren sichtbarer Teil
///   (TInterfaceChanges.VisibleKey: Text bis vor implementation, bei inline/Generics mit implementation), deren
///   Include- und Formulardateien (geerbte Formulare). Die Hülle ist TUsesGraph.VisibleInterfaces, die Umkehrung von
///   RecompileSet: die direkt verwendeten Units und, über deren interface-uses weitergereicht, deren Units. Eine
///   Änderung nur im implementation-Teil einer Unit ändert also nur ihren eigenen Schlüssel; eine Änderung im
///   interface-Teil auch die Schlüssel aller Units, die sie so erreichen.
/// - Eine Datei, die der Index nicht als Projekt-Unit kennt, hat keine bekannte Hülle: Ihr Schlüssel folgt dem Stand
///   des ganzen Projekts.
/// - ProjectKey: Inhalt (Hash im Index) und Include-Dateien aller Projekt-Units; Grundlage für die projektweiten
///   Regeln, die bei jeder Änderung neu rechnen.
/// - LibraryKey: Inhalt der Bibliotheks-Units (RTL, VCL, Suchpfade); steht im Laufschlüssel, ändert sich selten.
/// Lesen und Stempeln übernimmt der Aufrufer (Datei auf der Platte bzw. Speicher im Test). UnitKey ist threadsicher:
/// Es liest nur die im Konstruktor berechneten Teile und stempelt die eigene Formulardatei.</remarks>
unit Core.Linter.FindingsKeys;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.UsesGraph;

type
  /// <summary>Liest den Text der Datei AFileName; False, wenn es sie nicht gibt.</summary>
  TLinterTextReader = reference to function(const AFileName: string; out AText: string): Boolean;
  /// <summary>Stand der Datei AFileName als Text (z. B. Größe und Zeitstempel); '' ohne Datei.</summary>
  TLinterFileStamp = reference to function(const AFileName: string): string;

  TLinterFindingsKeys = class
  private
    FReader: TLinterTextReader;
    FStamp: TLinterFileStamp;
    /// <summary>Datei (PathKey) → Teile des Schlüssels außer Text und eigener Formulardatei: Include-Dateien und
    /// Hülle.</summary>
    FInputs: TDictionary<string, string>;
    FProjectKey: string;
    FLibraryKey: string;
    /// <summary>Schlüssel eines Pfads: Kleinbuchstaben, „\“ als „/“.</summary>
    class function PathKey(const AFileName: string): string; static;
    /// <summary>Stand der Formulardateien (.dfm, .fmx) neben AFileName.</summary>
    function FormStamps(const AFileName: string): string;
    /// <summary>Stand der Include-Dateien von AUnit.</summary>
    function IncludeStamps(const AUnit: TUnitIndex): string;
    /// <summary>Was andere Units vom Knoten ANode sehen: sichtbarer Teil, Include- und Formulardateien.</summary>
    function VisibleOf(AGraph: TUsesGraph; ANode: Integer; const AUnits: TDictionary<string, TUnitIndex>): string;
    /// <summary>Hash über das, was ANode von seiner Hülle sieht; AVisible: bereits berechnete Teile je Knoten.
    /// </summary>
    function HullOf(AGraph: TUsesGraph; ANode: Integer; const AUnits: TDictionary<string, TUnitIndex>;
      AVisible: TDictionary<Integer, string>): string;
    /// <summary>Füllt FInputs für jede Projekt-Unit aus AUnits (Bibliotheks-Units zählen nicht); ANamespaces für
    /// uses-Namen ohne Präfix.</summary>
    procedure AddInputs(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
    /// <summary>Setzt FProjectKey und FLibraryKey aus Datei und Hash der Units, bei Projekt-Units auch aus dem Stand
    /// ihrer Include-Dateien; unabhängig von der Reihenfolge in AUnits.</summary>
    procedure AddTotals(const AUnits: TArray<TUnitIndex>);
  public
    /// <summary>Schlüssel für die Units AUnits des Index; ANamespaces für uses-Namen ohne Präfix.</summary>
    constructor Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
      const AReader: TLinterTextReader; const AStamp: TLinterFileStamp);
    destructor Destroy; override;
    /// <summary>Stand der Datei AFileName auf der Platte: Größe und Zeitstempel; '' ohne Datei.</summary>
    class function DiskStamp(const AFileName: string): string; static;
    /// <summary>DiskStamp als TLinterFileStamp.</summary>
    class function DiskStamps: TLinterFileStamp; static;
    /// <summary>Schlüssel der unit-lokalen Eingaben der Datei AFileName mit dem Inhalt AText. Threadsicher.</summary>
    function UnitKey(const AFileName, AText: string): string;
    /// <summary>Stand aller Projekt-Units für die projektweiten Regeln.</summary>
    property ProjectKey: string read FProjectKey;
    /// <summary>Stand der Bibliotheks-Units für den Laufschlüssel.</summary>
    property LibraryKey: string read FLibraryKey;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Hash,
  Atlas.Common.Architecture.InterfaceChange;

const
  cFormExtensions: array[0..1] of string = ('.dfm', '.fmx');

{ TLinterFindingsKeys }

constructor TLinterFindingsKeys.Create(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>;
  const AReader: TLinterTextReader; const AStamp: TLinterFileStamp);
begin
  inherited Create;
  FReader := AReader;
  FStamp := AStamp;
  FInputs := TDictionary<string, string>.Create;
  AddTotals(AUnits);
  AddInputs(AUnits, ANamespaces);
end;

destructor TLinterFindingsKeys.Destroy;
begin
  FInputs.Free;
  inherited Destroy;
end;

class function TLinterFindingsKeys.DiskStamp(const AFileName: string): string;
begin
  Result := '';
  if TFile.Exists(AFileName) then
  begin
    Result := Format('%d|%s', [TFile.GetSize(AFileName),
      FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(AFileName))]);
  end;
end;

class function TLinterFindingsKeys.DiskStamps: TLinterFileStamp;
begin
  Result :=
    function(const AFileName: string): string
    begin
      Result := DiskStamp(AFileName);
    end;
end;

class function TLinterFindingsKeys.PathKey(const AFileName: string): string;
begin
  Result := LowerCase(StringReplace(AFileName, '\', '/', [rfReplaceAll]));
end;

function TLinterFindingsKeys.FormStamps(const AFileName: string): string;
var
  mExtension: string;
begin
  Result := '';
  for mExtension in cFormExtensions do
  begin
    Result := Result + '|' + FStamp(ChangeFileExt(AFileName, mExtension));
  end;
end;

function TLinterFindingsKeys.IncludeStamps(const AUnit: TUnitIndex): string;
var
  mInclude: string;
begin
  Result := '';
  for mInclude in AUnit.Includes do
  begin
    Result := Result + '|' + mInclude + '=' + FStamp(mInclude);
  end;
end;

procedure TLinterFindingsKeys.AddTotals(const AUnits: TArray<TUnitIndex>);
var
  mProject, mLibrary: TStringList;
  mUnit: TUnitIndex;
begin
  mProject := TStringList.Create;
  mLibrary := TStringList.Create;
  try
    for mUnit in AUnits do
    begin
      if mUnit.Library_ then
      begin
        mLibrary.Add(mUnit.FileName + '|' + mUnit.Hash);
      end
      else
      begin
        mProject.Add(mUnit.FileName + '|' + mUnit.Hash + IncludeStamps(mUnit));
      end;
    end;
    // Die Reihenfolge des Index ist nicht zugesichert.
    mProject.Sort;
    mLibrary.Sort;
    FProjectKey := THashSHA2.GetHashString(mProject.Text);
    FLibraryKey := THashSHA2.GetHashString(mLibrary.Text);
  finally
    mLibrary.Free;
    mProject.Free;
  end;
end;

function TLinterFindingsKeys.VisibleOf(AGraph: TUsesGraph; ANode: Integer;
  const AUnits: TDictionary<string, TUnitIndex>): string;
var
  mNode: TUsesNode;
  mUnit: TUnitIndex;
  mText: string;
begin
  mNode := AGraph.Node(ANode);
  // Nicht lesbar: der Hash aus dem Index, damit eine Änderung trotzdem auffällt.
  if FReader(mNode.FileName, mText) then
  begin
    Result := TInterfaceChanges.VisibleKey(mText);
  end
  else
  begin
    Result := 'hash:' + mNode.Hash;
  end;
  Result := mNode.UnitName + '|' + Result + FormStamps(mNode.FileName);
  if AUnits.TryGetValue(PathKey(mNode.FileName), mUnit) then
  begin
    Result := Result + IncludeStamps(mUnit);
  end;
end;

function TLinterFindingsKeys.HullOf(AGraph: TUsesGraph; ANode: Integer;
  const AUnits: TDictionary<string, TUnitIndex>; AVisible: TDictionary<Integer, string>): string;
var
  mParts: TStringList;
  mOther: Integer;
  mVisible: string;
begin
  mParts := TStringList.Create;
  try
    // VisibleInterfaces ist nach Name sortiert.
    for mOther in AGraph.VisibleInterfaces(ANode) do
    begin
      if not AVisible.TryGetValue(mOther, mVisible) then
      begin
        mVisible := VisibleOf(AGraph, mOther, AUnits);
        AVisible.Add(mOther, mVisible);
      end;
      mParts.Add(mVisible);
    end;
    Result := THashSHA2.GetHashString(mParts.Text);
  finally
    mParts.Free;
  end;
end;

procedure TLinterFindingsKeys.AddInputs(const AUnits: TArray<TUnitIndex>; const ANamespaces: TArray<string>);
var
  mOptions: TUsesGraphOptions;
  mGraph: TUsesGraph;
  mUnits: TDictionary<string, TUnitIndex>;
  mVisible: TDictionary<Integer, string>;
  mUnit: TUnitIndex;
  mNode: Integer;
begin
  mOptions := TUsesGraphOptions.Default;
  mOptions.Namespaces := ANamespaces;
  mGraph := TUsesGraph.Create(AUnits, mOptions);
  mUnits := TDictionary<string, TUnitIndex>.Create;
  mVisible := TDictionary<Integer, string>.Create;
  try
    for mUnit in AUnits do
    begin
      if not mUnit.Library_ then
      begin
        mUnits.AddOrSetValue(PathKey(mUnit.FileName), mUnit);
      end;
    end;
    for mUnit in mUnits.Values do
    begin
      mNode := mGraph.IndexOfFile(mUnit.FileName);
      if mNode >= 0 then
      begin
        FInputs.AddOrSetValue(PathKey(mUnit.FileName), IncludeStamps(mUnit) + '|hull:' +
          HullOf(mGraph, mNode, mUnits, mVisible));
      end;
    end;
  finally
    mVisible.Free;
    mUnits.Free;
    mGraph.Free;
  end;
end;

function TLinterFindingsKeys.UnitKey(const AFileName, AText: string): string;
var
  mInputs: string;
begin
  if not FInputs.TryGetValue(PathKey(AFileName), mInputs) then
  begin
    mInputs := 'project:' + FProjectKey;
  end;
  Result := THashSHA2.GetHashString(THashSHA2.GetHashString(AText) + FormStamps(AFileName) + '|' + mInputs);
end;

end.
