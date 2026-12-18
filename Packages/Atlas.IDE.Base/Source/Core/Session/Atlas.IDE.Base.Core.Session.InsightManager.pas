/// <summary>Wahl des Code-Insight-Managers der IDE für Pascal: Atlas oder DelphiLSP.</summary>
/// <remarks>
/// Wahl des Code-Insight-Managers der IDE für Pascal (Tools › Optionen › Editor › Quelltext, „Insight Provider“).
/// Die IDE fragt nur den gewählten Manager; steht dort Atlas, startet sie DelphiLSP nie. Fehlt das Modul mit der
/// Vervollständigung (nur Base installiert), bliebe der Editor so ohne jede Liste. Base stellt dann auf den Manager
/// der IDE um und merkt sich das; kommt eine Vervollständigung zurück, stellt es nur zurück, was es selbst umgestellt
/// hat. Die IDE liest die Wahl beim Start, die Änderung wirkt also ab dem nächsten Start.</remarks>
unit Atlas.IDE.Base.Core.Session.InsightManager;

interface

type
  /// <summary>Gewählter Manager und ob Atlas ihn umgestellt hat.</summary>
  TAtlasInsightManagerState = record
    Manager: string;
    SwitchedByAtlas: Boolean;
  end;

  TAtlasInsightManagerChoice = class
  public
    const
      /// <summary>IDString des Atlas-Managers.</summary>
      cAtlasManager = 'Atlas.CodeInsight';
      /// <summary>IDString des Managers der IDE (DelphiLSP).</summary>
      cIdeManager = 'Borland.CodeInsight.LSP.Pascal';
    /// <summary>Zustand aus Manager und Merker.</summary>
    class function State(const AManager: string; ASwitchedByAtlas: Boolean): TAtlasInsightManagerState; static;
    /// <summary>Nächster Zustand: AHasSource, wenn ein Modul Vervollständigung oder Parameter-Hint anmeldet.</summary>
    class function Next(const AState: TAtlasInsightManagerState; AHasSource: Boolean): TAtlasInsightManagerState;
      static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasInsightManagerChoice }

class function TAtlasInsightManagerChoice.State(const AManager: string;
  ASwitchedByAtlas: Boolean): TAtlasInsightManagerState;
begin
  Result.Manager := AManager;
  Result.SwitchedByAtlas := ASwitchedByAtlas;
end;

class function TAtlasInsightManagerChoice.Next(const AState: TAtlasInsightManagerState;
  AHasSource: Boolean): TAtlasInsightManagerState;
begin
  Result := AState;
  if not AHasSource then
  begin
    // Nur die Wahl Atlas umstellen; was der Benutzer sonst gewählt hat, bleibt.
    if SameText(AState.Manager, cAtlasManager) then
    begin
      Result := State(cIdeManager, True);
    end;
    Exit;
  end;
  // Mit Vervollständigung nur zurückstellen, was Atlas umgestellt hat und der Benutzer seither nicht geändert hat.
  if AState.SwitchedByAtlas and SameText(AState.Manager, cIdeManager) then
  begin
    Result.Manager := cAtlasManager;
  end;
  Result.SwitchedByAtlas := False;
end;

end.
