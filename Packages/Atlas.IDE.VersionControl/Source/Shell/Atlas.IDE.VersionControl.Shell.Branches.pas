/// <summary>Namen der Branches einer Arbeitskopie für die Auswahllisten des Moduls, im Hintergrund gelesen.</summary>
/// <remarks>
/// Branches für die Auswahllisten des Moduls (Formularvergleich #2583, Vergleichsbasis der Änderungsmarken #898): liest
/// sie über IAtlasVcsService im Hintergrund (Git und SVN, IAtlasVcsHistory). Nur im Hauptthread aufrufen.</remarks>
unit Atlas.IDE.VersionControl.Shell.Branches;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Branches einer Arbeitskopie für Auswahllisten.</summary>
  TAtlasVcsShellBranches = class
  public
    /// <summary>Liest die Branches zur Arbeitskopie um AFolder und gibt ihre Namen im Hauptthread an ADone (leer ohne
    /// Arbeitskopie oder bei einem Fehler); False, wenn der Lauf nicht startet.</summary>
    class function Load(const AVcs: IAtlasVcsService; const AFolder: string;
      const ADone: TProc<TArray<string>>): Boolean; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract;

/// <summary>Namen aller Branches von AVcs; läuft im Hintergrund.</summary>
/// <remarks>Unter SVN aus dem üblichen Aufbau (branches neben trunk), nicht aus vcs.branch.svn.location: Nur dort
/// findet der Vergleich (IAtlasVcsComparison) einen Branch nach seinem Namen.</remarks>
function ReadBranches(const AVcs: IAtlasVersionControl): TArray<string>;
var
  mHistory: IAtlasVcsHistory;
  mBranches: TArray<TAtlasVcsRef>;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(AVcs, IAtlasVcsHistory, mHistory) and
    (mHistory.AllBranches(TAtlasVcsSvnBranchOptions.Default, mBranches) = TAtlasVcsOutcome.Ok) then
  begin
    SetLength(Result, Length(mBranches));
    for mIndex := 0 to High(mBranches) do
    begin
      Result[mIndex] := mBranches[mIndex].Name;
    end;
  end;
end;

{ TAtlasVcsShellBranches }

class function TAtlasVcsShellBranches.Load(const AVcs: IAtlasVcsService; const AFolder: string;
  const ADone: TProc<TArray<string>>): Boolean;
var
  mDone: TProc<TArray<string>>;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<string>;
begin
  mDone := ADone;
  mVcs := AVcs.ForFolder(AFolder, 0);
  mBranches := nil;
  Result := AVcs.Run(
    procedure
    begin
      mBranches := ReadBranches(mVcs);
    end,
    procedure
    begin
      mDone(mBranches);
    end);
end;

end.
