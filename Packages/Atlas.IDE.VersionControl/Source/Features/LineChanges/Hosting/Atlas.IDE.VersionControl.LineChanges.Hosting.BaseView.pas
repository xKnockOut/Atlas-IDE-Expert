/// <summary>Dialog „Vergleichsbasis der Änderungsmarken“ ohne VCL: Einträge der Auswahl, Vorauswahl und die gewählte
/// Basis.</summary>
/// <remarks>
/// Ansicht des Dialogs „Vergleichsbasis der Änderungsmarken“ (#898), ohne VCL und Open Tools API: letzter Stand der
/// Arbeitskopie, neuester Stand im Repository, Abzweigpunkt und anderer Branch, jeweils mit dem Namen, den Git bzw. SVN
/// dafür haben. Eine Revision bietet der Dialog nur an, wenn sie schon gewählt ist (aus der Datei).</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison;

type
  /// <summary>Womit der Dialog beginnt.</summary>
  TAtlasLineBaseQuestion = record
    /// <summary>Jetzige Basis.</summary>
    Current: TAtlasVcsBase;
    /// <summary>System der Datei im Editor für die Namen der Stände; None ohne.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Hauptbranch des aktiven Projekts; '' ohne.</summary>
    MainBranch: string;
  end;

  /// <summary>Auswahl und Texte des Dialogs ohne VCL.</summary>
  TAtlasLineBaseView = class
  public
    /// <summary>Arten der Auswahl in Reihenfolge.</summary>
    class function Kinds(const AQuestion: TAtlasLineBaseQuestion): TArray<TAtlasVcsBaseKind>; static;
    /// <summary>Beschriftung je Art.</summary>
    class function Captions(const AQuestion: TAtlasLineBaseQuestion): TArray<string>; static;
    /// <summary>Eintrag der jetzigen Basis.</summary>
    class function Choice(const AQuestion: TAtlasLineBaseQuestion): Integer; static;
    /// <summary>Braucht der Eintrag AIndex einen Branch?</summary>
    class function NeedsBranch(const AQuestion: TAtlasLineBaseQuestion; AIndex: Integer): Boolean; static;
    /// <summary>Basis zum Eintrag AIndex mit dem Branch ABranch; False ohne Auswahl oder solange der Branch fehlt.
    /// </summary>
    class function Chosen(const AQuestion: TAtlasLineBaseQuestion; AIndex: Integer; const ABranch: string;
      out ABase: TAtlasVcsBase): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

{ TAtlasLineBaseView }

class function TAtlasLineBaseView.Kinds(const AQuestion: TAtlasLineBaseQuestion): TArray<TAtlasVcsBaseKind>;
begin
  Result := TArray<TAtlasVcsBaseKind>.Create(TAtlasVcsBaseKind.WorkingCopy, TAtlasVcsBaseKind.Upstream,
    TAtlasVcsBaseKind.BranchPoint, TAtlasVcsBaseKind.Branch);
  if AQuestion.Current.Kind = TAtlasVcsBaseKind.Revision then
  begin
    Result := Result + TArray<TAtlasVcsBaseKind>.Create(TAtlasVcsBaseKind.Revision);
  end;
end;

class function TAtlasLineBaseView.Captions(const AQuestion: TAtlasLineBaseQuestion): TArray<string>;
var
  mKinds: TArray<TAtlasVcsBaseKind>;
  mIndex: Integer;
begin
  mKinds := Kinds(AQuestion);
  Result := nil;
  SetLength(Result, Length(mKinds));
  for mIndex := 0 to High(mKinds) do
  begin
    if mKinds[mIndex] = TAtlasVcsBaseKind.Branch then
    begin
      Result[mIndex] := TAtlasVcsLineChangesTexts.Text(TAtlasVcsLineChangesTextId.BaseOtherBranch);
    end
    else
    begin
      Result[mIndex] := TAtlasLineChangesCaptions.BaseText(TAtlasVcsBase.Make(mKinds[mIndex], AQuestion.Current.Name),
        AQuestion.Kind, AQuestion.MainBranch);
    end;
  end;
end;

class function TAtlasLineBaseView.Choice(const AQuestion: TAtlasLineBaseQuestion): Integer;
var
  mKinds: TArray<TAtlasVcsBaseKind>;
  mIndex: Integer;
begin
  Result := 0;
  mKinds := Kinds(AQuestion);
  for mIndex := 0 to High(mKinds) do
  begin
    if mKinds[mIndex] = AQuestion.Current.Kind then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasLineBaseView.NeedsBranch(const AQuestion: TAtlasLineBaseQuestion; AIndex: Integer): Boolean;
var
  mKinds: TArray<TAtlasVcsBaseKind>;
begin
  mKinds := Kinds(AQuestion);
  Result := (AIndex >= 0) and (AIndex <= High(mKinds)) and (mKinds[AIndex] = TAtlasVcsBaseKind.Branch);
end;

class function TAtlasLineBaseView.Chosen(const AQuestion: TAtlasLineBaseQuestion; AIndex: Integer;
  const ABranch: string; out ABase: TAtlasVcsBase): Boolean;
var
  mKinds: TArray<TAtlasVcsBaseKind>;
begin
  ABase := AQuestion.Current;
  mKinds := Kinds(AQuestion);
  Result := (AIndex >= 0) and (AIndex <= High(mKinds));
  if Result and NeedsBranch(AQuestion, AIndex) then
  begin
    Result := ABranch.Trim <> '';
    ABase := TAtlasVcsBase.Make(TAtlasVcsBaseKind.Branch, ABranch.Trim);
  end
  else if Result and (mKinds[AIndex] <> TAtlasVcsBaseKind.Revision) then
  begin
    ABase := TAtlasVcsBase.Make(mKinds[AIndex], '');
  end;
end;

end.
