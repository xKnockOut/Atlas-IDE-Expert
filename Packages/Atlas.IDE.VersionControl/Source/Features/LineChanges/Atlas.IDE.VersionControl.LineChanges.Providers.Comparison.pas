/// <summary>Stellt die Vergleichsbasis der Änderungsmarken als IAtlasLineComparison für das Hosting bereit.</summary>
/// <remarks>
/// Vergleichsbasis der geöffneten Projektgruppe (#898): Wahl aus der Ablage (TAtlasBaseChoices), sonst aus der
/// Einstellung editor.gitGutter.base. Gelesen wird die Ablage beim ersten Zugriff, geschrieben bei jeder Wahl. Projekt,
/// Einstellung, Hauptbranch und Datei reicht die Shell als TAtlasLineComparisonSources herein.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Providers.Comparison;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Internals.Comparison;

type
  /// <summary>Was die Vergleichsbasis von der IDE braucht (Hauptthread).</summary>
  TAtlasLineComparisonSources = record
    /// <summary>Projektgruppe, ohne gespeicherte Gruppe das aktive Projekt; '' ohne Projekt.</summary>
    GroupKey: TFunc<string>;
    /// <summary>Einstellung editor.gitGutter.base.</summary>
    DefaultBase: TFunc<string>;
    /// <summary>Hauptbranch des aktiven Projekts; '' heißt raten.</summary>
    MainBranch: TFunc<string>;
    /// <summary>Datei der Ablage.</summary>
    FileName: string;
  end;

  /// <summary>Vergleichsbasis der geöffneten Projektgruppe aus Ablage und Einstellung.</summary>
  TAtlasLineComparisonProvider = class(TInterfacedObject, IAtlasLineComparison)
  private
    FSources: TAtlasLineComparisonSources;
    FChoices: TAtlasBaseChoices;
    /// <summary>Darf die Ablage geschrieben werden? Nicht, wenn sie sich nicht lesen ließ.</summary>
    FWritable: Boolean;
    /// <summary>Liest die Ablage; lässt sie sich gerade nicht lesen, bleibt die gemerkte Wahl.</summary>
    procedure ReadStore;
    /// <summary>Schreibt die gemerkte Wahl; Fehler stehen im Protokoll.</summary>
    procedure WriteStore;
    /// <summary>Gemerkte Wahl; liest die Ablage beim ersten Mal.</summary>
    function Choices: TAtlasBaseChoices;
  public
    /// <summary>Basis mit den Zugängen ASources; die Ablage wird erst beim ersten Zugriff gelesen.</summary>
    constructor Create(const ASources: TAtlasLineComparisonSources);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Current: TAtlasVcsBase;
    /// <inheritdoc/>
    procedure Choose(const ABase: TAtlasVcsBase);
    /// <inheritdoc/>
    function MainBranch: string;
    /// <inheritdoc/>
    function Read(const AVcs: IAtlasVersionControl; const AFileName: string; const ABase: TAtlasVcsBase;
      const AMainBranch: string): TAtlasLineStand;
  end;

implementation

uses
  Atlas.Plugin.Files.DataFile;

const
  /// <summary>Name der Ablage im Protokoll.</summary>
  cProtocolName = 'Vergleichsbasis'; // german-ok Protokoll

{ TAtlasLineComparisonProvider }

constructor TAtlasLineComparisonProvider.Create(const ASources: TAtlasLineComparisonSources);
begin
  inherited Create;
  FSources := ASources;
end;

destructor TAtlasLineComparisonProvider.Destroy;
begin
  FChoices.Free;
  inherited Destroy;
end;

procedure TAtlasLineComparisonProvider.ReadStore;
var
  mChoices: TAtlasBaseChoices;
begin
  mChoices := TAtlasBaseChoices.Create;
  FWritable := TAtlasDataFile.Writable(TAtlasDataFile.Load(FSources.FileName, cProtocolName,
    function(const AText: string): Boolean
    begin
      Result := mChoices.Load(AText);
    end));
  if FWritable or (FChoices = nil) then
  begin
    FChoices.Free;
    FChoices := mChoices;
  end
  else
  begin
    mChoices.Free;
  end;
end;

procedure TAtlasLineComparisonProvider.WriteStore;
begin
  try
    TAtlasDataFile.Write(FSources.FileName, FChoices.ToText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

function TAtlasLineComparisonProvider.Choices: TAtlasBaseChoices;
begin
  if FChoices = nil then
  begin
    ReadStore;
  end;
  Result := FChoices;
end;

function TAtlasLineComparisonProvider.Current: TAtlasVcsBase;
begin
  Result := Choices.BaseOf(FSources.GroupKey(), FSources.DefaultBase());
end;

procedure TAtlasLineComparisonProvider.Choose(const ABase: TAtlasVcsBase);
var
  mKey: string;
begin
  mKey := FSources.GroupKey();
  if mKey <> '' then
  begin
    // Eine zweite IDE kann inzwischen die Wahl einer anderen Projektgruppe geschrieben haben.
    ReadStore;
  end;
  Choices.Choose(mKey, FSources.DefaultBase(), ABase);
  if (mKey <> '') and FWritable then
  begin
    WriteStore;
  end;
end;

function TAtlasLineComparisonProvider.MainBranch: string;
begin
  Result := FSources.MainBranch();
end;

function TAtlasLineComparisonProvider.Read(const AVcs: IAtlasVersionControl; const AFileName: string;
  const ABase: TAtlasVcsBase; const AMainBranch: string): TAtlasLineStand;
begin
  Result := TAtlasLineStands.Read(AVcs, AFileName, ABase, AMainBranch);
end;

end.
