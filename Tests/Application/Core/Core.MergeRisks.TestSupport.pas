unit Core.MergeRisks.TestSupport;

// Gemeinsames Test-Repository der Tests von get_merge_risks und --merge-risks (#3637) mit echtem git: Branch ziel
// ändert Basis.pas, Branch feature legt Neu.pas an und ist ausgecheckt. Dazu ein Index mit einer kleinen Unit System
// (ohne sie ist die Namensprüfung nicht möglich).

interface

uses
  Atlas.Common.Index.Contract;

type
  TMergeRiskRepository = class
  private
    FFolder: string;
    FGit: string;
  public
    /// <summary>Leerer Ordner mit Src im Temp-Ordner, noch ohne Repository.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Führt git mit AArguments im Ordner aus und liefert die Ausgabe.</summary>
    function Git(const AArguments: TArray<string>): string;
    /// <summary>Schreibt Src\AName.</summary>
    procedure Put(const AName, AText: string);
    procedure Commit(const AMessage: string);
    /// <summary>Repository mit Basis.pas und Nutzer.pas; Branch ziel ersetzt in Basis.pas AOld durch ANew, Branch
    /// feature legt Neu.pas mit den Anweisungen ANeu an und ist ausgecheckt.</summary>
    procedure Prepare(const AOld, ANew, ANeu: string);
    /// <summary>Ist git vorhanden?</summary>
    function HasGit: Boolean;
    /// <summary>Index mit der Unit System; die Units des Repositorys kommen aus git.</summary>
    class function SystemIndex: ISymbolIndex; static;
    property Folder: string read FFolder;
    property GitTool: string read FGit;
  end;

const
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBox = class'#10 +
    '  public'#10 +
    '    Wert: Integer;'#10 +
    '  end;'#10 +
    '  TMarke = class'#10 +
    '  end;'#10 +
    'procedure Zaehle;'#10 +
    'implementation'#10 +
    'procedure Zaehle;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;
  cNutzer =
    'unit Nutzer;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'var'#10 +
    '  B: TBox;'#10 +
    'initialization'#10 +
    '  B := TBox.Create;'#10 +
    'end.'#10;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.VcsTools,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Shell.Composition.Platform,
  Core.VersionControl.TestSupport;

const
  cSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TObject = class'#10 +
    '    constructor Create;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'constructor TObject.Create;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cNeuHead =
    'unit Neu;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Basis;'#10 +
    'procedure Los;'#10 +
    'var'#10 +
    '  B: TBox; M: TMarke; Z: Integer;'#10 +
    'begin'#10 +
    '  B := TBox.Create;'#10;
  cNeuTail =
    'end;'#10 +
    'end.'#10;

{ TMergeRiskRepository }

constructor TMergeRiskRepository.Create;
begin
  inherited Create;
  FGit := TNeededVcsTools.Git('Core.MergeRisks.TestSupport');
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasMergeRisks-' + TGUID.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Src'));
end;

destructor TMergeRiskRepository.Destroy;
begin
  RemoveFolder(FFolder);
  inherited;
end;

function TMergeRiskRepository.HasGit: Boolean;
begin
  Result := FGit <> '';
end;

function TMergeRiskRepository.Git(const AArguments: TArray<string>): string;
begin
  Result := Exec(TShellPlatformAdapters.CreateVcsRunner(True, nil), FGit, AArguments, FFolder);
end;

procedure TMergeRiskRepository.Put(const AName, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(TPath.Combine(FFolder, 'Src'), AName), AText, TEncoding.UTF8);
end;

procedure TMergeRiskRepository.Commit(const AMessage: string);
begin
  Git(['add', '-A']);
  Git(['commit', '-q', '-m', AMessage]);
end;

procedure TMergeRiskRepository.Prepare(const AOld, ANew, ANeu: string);
begin
  InitGit(TShellPlatformAdapters.CreateVcsRunner(True, nil), FGit, FFolder, 'Atlas Test');
  Put('Basis.pas', cBasis);
  Put('Nutzer.pas', cNutzer);
  Commit('Basis');
  Git(['branch', 'feature']);
  Git(['checkout', '-q', '-b', 'ziel']);
  Put('Basis.pas', cBasis.Replace(AOld, ANew));
  Commit('Ziel geändert (#7)');
  Git(['checkout', '-q', 'feature']);
  Put('Neu.pas', cNeuHead + ANeu + cNeuTail);
  Commit('Neu.pas');
end;

class function TMergeRiskRepository.SystemIndex: ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cSystem, TPath.Combine(TPath.GetTempPath, 'System.pas'), nil));
end;

end.
