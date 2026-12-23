/// <summary>„Nur neuer Code“ ohne VCL: Text der Statuszeile aus den Zählern der Ansicht und der Antwort des
/// Servers.</summary>
/// <remarks>
/// „Nur neuer Code“ im Fenster „Atlas-Prüfung“ (#2374), ohne VCL: Text der Statuszeile („12 neu · 1846 gesamt ·
/// Basis: Abzweig von main“) aus den Zählern der Ansicht (Total und AllAges, TAtlasFindingCounts) und der Antwort von
/// atlas/changedLines (TAtlasChangedAnswer), dazu die Sperren des Schalters: ohne Versionsverwaltung ganz, unter SVN
/// die Basis branch (SVN kennt keinen Abzweig). Fenster, Klappmenü und Statusleiste rufen nur diese Unit.</remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

interface

uses
  Atlas.Plugin.Problems.NewCode;

{$SCOPEDENUMS ON}

type
  /// <summary>Warum der Schalter oder die gewählte Basis gesperrt ist; None = frei.</summary>
  TAtlasNewCodeBlock = (None, NoVcs, BranchNeedsGit);

  TAtlasNewCodeStatus = class
  public
    /// <summary>„n neu · m gesamt“: ANew angezeigte Befunde, AAll ohne den Filter „Nur neu“.</summary>
    class function Counter(ANew, AAll: Integer): string; static;
    /// <summary>„Basis: …“ aus der Antwort, mit Hinweis, wenn der Server eine andere Basis nehmen musste.</summary>
    class function BaseText(const AAnswer: TAtlasChangedAnswer): string; static;
    /// <summary>Zähler und Basis für die Statuszeile.</summary>
    class function Status(ANew, AAll: Integer; const AAnswer: TAtlasChangedAnswer): string; static;
    /// <summary>Warum die geänderten Zeilen fehlen: AReason vom Server bzw. aus dem Vergleich der Arbeitskopien; ''
    /// = der allgemeine Text.</summary>
    class function Failure(const AReason: string): string; static;
    /// <summary>Sperre für Versionsverwaltung AVcs ("Git", "SVN", '' = keine) und Basis ABase.</summary>
    class function Block(const AVcs, ABase: string): TAtlasNewCodeBlock; static;
    /// <summary>Grund einer Sperre für Hinweis und Klappmenü; '' bei None.</summary>
    class function Reason(ABlock: TAtlasNewCodeBlock): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  cBaseBranch = 'branch';
  cBaseDays = 'days';
  cVcsSvn = 'SVN';

{ TAtlasNewCodeStatus }

class function TAtlasNewCodeStatus.Counter(ANew, AAll: Integer): string;
begin
  Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeCounter, [ANew, AAll]);
end;

class function TAtlasNewCodeStatus.BaseText(const AAnswer: TAtlasChangedAnswer): string;
begin
  if SameText(AAnswer.Base, cBaseBranch) then
  begin
    Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeBaseBranch, [AAnswer.Ref]);
  end
  else if SameText(AAnswer.Base, cBaseDays) then
  begin
    Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeBaseDays, [AAnswer.Days]);
  end
  else
  begin
    Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeBaseUncommitted);
  end;
  if AAnswer.Substituted then
  begin
    Result := Result + TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeSubstituted, [AAnswer.Vcs]);
  end;
end;

class function TAtlasNewCodeStatus.Status(ANew, AAll: Integer; const AAnswer: TAtlasChangedAnswer): string;
begin
  Result := Counter(ANew, AAll) + ' · ' + BaseText(AAnswer);
end;

class function TAtlasNewCodeStatus.Failure(const AReason: string): string;
begin
  if AReason = '' then
  begin
    Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeFailed);
  end
  else
  begin
    Result := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeFailedReason, [AReason]);
  end;
end;

class function TAtlasNewCodeStatus.Block(const AVcs, ABase: string): TAtlasNewCodeBlock;
begin
  if Trim(AVcs) = '' then
  begin
    Exit(TAtlasNewCodeBlock.NoVcs);
  end;
  if SameText(AVcs, cVcsSvn) and SameText(ABase, cBaseBranch) then
  begin
    Exit(TAtlasNewCodeBlock.BranchNeedsGit);
  end;
  Result := TAtlasNewCodeBlock.None;
end;

class function TAtlasNewCodeStatus.Reason(ABlock: TAtlasNewCodeBlock): string;
begin
  case ABlock of
    TAtlasNewCodeBlock.NoVcs:
      Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeNoVcs);
    TAtlasNewCodeBlock.BranchNeedsGit:
      Result := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeBranchNeedsGit);
  else
    Result := '';
  end;
end;

end.
