/// <summary>Ergebniszeilen von Mehrfach-Builds und Bau-Zwilling für Tests.</summary>
unit Atlas.Tests.MatrixRows;

interface

uses
  Atlas.IDE.Build.Framework.MatrixRows.Contract;

type
  /// <summary>Zeilen, wie sie ein Lauf liefert.</summary>
  TMatrixRows = class
  public
    /// <summary>Zeile des Projekts AProject für Win64/Debug im Zustand AState, ohne Meldungen.</summary>
    class function Project(const AProject: string; AState: TAtlasMatrixState): TAtlasMatrixRow; static;
  end;

implementation

{ TMatrixRows }

class function TMatrixRows.Project(const AProject: string; AState: TAtlasMatrixState): TAtlasMatrixRow;
begin
  Result := Default(TAtlasMatrixRow);
  Result.Combo.Project := AProject;
  Result.Combo.Platform := 'Win64';
  Result.Combo.Config := 'Debug';
  Result.State := AState;
end;

end.
