/// <summary>Befehl „Änderungsmarken vergleichen mit …“: fragt nach der Vergleichsbasis und lädt die Marken neu.
/// </summary>
/// <remarks>
/// Befehl „Änderungsmarken vergleichen mit …“ (#898): zeigt den Dialog TAtlasLineBaseDialog mit der jetzigen Basis,
/// merkt die Wahl für die geöffnete Projektgruppe (IAtlasLineComparison) und lässt die Marken neu vergleichen. Die
/// Branches liest die Shell im Hintergrund; kommen sie nach dem Schließen, verfallen sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison;

type
  /// <summary>Was der Befehl von der Shell braucht.</summary>
  TAtlasLineBaseServices = record
    /// <summary>Gewählte Basis und ihre Ablage.</summary>
    Comparison: IAtlasLineComparison;
    /// <summary>System der Datei im Editor; None ohne.</summary>
    Kind: TFunc<TAtlasVcsKind>;
    /// <summary>Liest die Namen der Branches im Hintergrund; False, wenn das gerade nicht geht.</summary>
    LoadBranches: TFunc<TProc<TArray<string>>, Boolean>;
    /// <summary>Andere Basis gewählt: Marken neu laden.</summary>
    Changed: TProc;
  end;

  /// <summary>Befehl „Änderungsmarken vergleichen mit …“: anmelden, ausführen, abmelden.</summary>
  TAtlasIdeLineBase = class
  private class var
    FServices: TAtlasLineBaseServices;
  public
    /// <summary>Übernimmt die Dienste der Shell.</summary>
    class procedure Install(const AServices: TAtlasLineBaseServices); static;
    /// <summary>Gibt die Dienste zurück (Entladen des Moduls).</summary>
    class procedure Uninstall; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Installed: Boolean; static;
    /// <summary>Jetzige Basis in Worten; '' ohne Dienste.</summary>
    class function CurrentText: string; static;
    /// <summary>Fragt nach der Basis und übernimmt sie.</summary>
    class procedure Choose; static;
  end;

implementation

uses
  Vcl.Controls,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseDialog,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseView,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions;

{ TAtlasIdeLineBase }

class procedure TAtlasIdeLineBase.Install(const AServices: TAtlasLineBaseServices);
begin
  FServices := AServices;
end;

class procedure TAtlasIdeLineBase.Uninstall;
begin
  FServices := Default(TAtlasLineBaseServices);
end;

class function TAtlasIdeLineBase.Installed: Boolean;
begin
  Result := FServices.Comparison <> nil;
end;

class function TAtlasIdeLineBase.CurrentText: string;
var
  mBase: TAtlasVcsBase;
  mKind: TAtlasVcsKind;
  mMainBranch: string;
begin
  Result := '';
  if not Installed then
  begin
    Exit;
  end;
  mBase := FServices.Comparison.Current;
  mKind := FServices.Kind();
  mMainBranch := '';
  // Den Hauptbranch zu bestimmen fragt die Platte, und Menüs holen den Text je Eintrag: nur, wenn er im Text steht.
  if (mBase.Kind = TAtlasVcsBaseKind.BranchPoint) and (mKind <> TAtlasVcsKind.Svn) then
  begin
    mMainBranch := FServices.Comparison.MainBranch;
  end;
  Result := TAtlasLineChangesCaptions.BaseText(mBase, mKind, mMainBranch);
end;

/// <summary>Zeigt den Dialog zu AQuestion; True mit der gewählten Basis in ABase.</summary>
function Ask(const AQuestion: TAtlasLineBaseQuestion; const ALoad: TFunc<TProc<TArray<string>>, Boolean>;
  out ABase: TAtlasVcsBase): Boolean;
var
  mDialog: TAtlasLineBaseDialog;
  mOpen: Boolean;
begin
  mDialog := TAtlasLineBaseDialog.CreateFor(nil, AQuestion);
  try
    mOpen := True;
    // Ohne Liste lässt sich der Name eintippen; nach dem Schließen erreicht das Ergebnis den Dialog nie.
    ALoad(
      procedure(ABranches: TArray<string>)
      begin
        if mOpen then
        begin
          mDialog.SetBranches(ABranches);
        end;
      end);
    Result := (mDialog.ShowModal = mrOk) and mDialog.Chosen(ABase);
  finally
    mOpen := False;
    mDialog.Free;
  end;
end;

class procedure TAtlasIdeLineBase.Choose;
var
  mQuestion: TAtlasLineBaseQuestion;
  mBase: TAtlasVcsBase;
begin
  if not Installed then
  begin
    Exit;
  end;
  mQuestion.Current := FServices.Comparison.Current;
  mQuestion.Kind := FServices.Kind();
  mQuestion.MainBranch := FServices.Comparison.MainBranch;
  // Solange der Dialog offen ist, kann das Modul entladen werden.
  if Ask(mQuestion, FServices.LoadBranches, mBase) and Installed then
  begin
    FServices.Comparison.Choose(mBase);
    FServices.Changed();
  end;
end;

end.
