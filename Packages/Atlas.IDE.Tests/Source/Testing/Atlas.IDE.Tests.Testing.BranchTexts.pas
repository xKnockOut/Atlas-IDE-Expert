/// <summary>Texte der Zweigabdeckung auf Deutsch und Englisch: Überschrift und Zeilen des Tooltips an den
/// Zweigmarken.</summary>
/// <remarks>
/// Texte der Zweigabdeckung (#2617) auf Deutsch und Englisch: Überschrift und Zeilen des Tooltips an den Zweigmarken.
/// Die Sprache bestimmt Base (`TAtlasStrings.Language`); jeder Aufruf liest sie neu. Die Hinweise zum Bericht
/// (veraltet, Pfad) teilt die Zweigmarke mit der Zeilenabdeckung (Atlas.IDE.Tests.Testing.Texts).</remarks>
unit Atlas.IDE.Tests.Testing.BranchTexts;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Branches;

{$SCOPEDENUMS ON}

type
  TAtlasBranchTextId = (
    // Überschrift: eine Seite einer Bedingung lief nie bzw. ein case-Zweig lief nie.
    TipHalf, TipHollow,
    // Die Seite je Art der Verzweigung.
    SideThen, SideElse, SideElseImplicit, SideCase, SideCaseElse, SideBody,
    // Hinweis: aus dem Zeilenbericht abgeleitet.
    TipDerived,
    // Beschriftung des Kontrollkästchens tests.coverage.branches.
    SettingsBranches);

  TAtlasBranchStrings = class
  public
    /// <summary>Text AId in der aktuellen Sprache von Base.</summary>
    class function Text(AId: TAtlasBranchTextId): string; static;
    /// <summary>Überschrift des Tooltips zur Form der Marke.</summary>
    class function Title(AGlyph: TAtlasTestBranchGlyph): string; static;
    /// <summary>Zeile des Tooltips für die Lücke AGap: welche Seite nie lief.</summary>
    class function SideText(const AGap: TAtlasBranchGap): string; static;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings;

const
  cTexts: array[TAtlasLanguage, TAtlasBranchTextId] of string = (
    ('Zweig in Tests nie erreicht',
     'case-Zweig in Tests nie erreicht',
     'dann-Zweig (then) des if: nie erreicht',
     'sonst-Zweig (else) des if: nie erreicht',
     'Fall „Bedingung falsch“ des if (ohne else): nie erreicht',
     'Zweig des case: nie erreicht',
     'else-Zweig des case: nie erreicht',
     'Rumpf der Schleife: nie erreicht',
     'Aus dem Zeilenbericht abgeleitet; Ziele in derselben Zeile wie die Bedingung bleiben ohne Marke.',
     'Zweigabdeckung zeigen (halb gefüllte Marke, wenn eine Seite einer Bedingung nie lief)'),
    ('Branch never reached in tests',
     'case branch never reached in tests',
     'then branch of the if: never reached',
     'else branch of the if: never reached',
     'case “condition false” of the if (no else): never reached',
     'branch of the case: never reached',
     'else branch of the case: never reached',
     'loop body: never reached',
     'Derived from the line report; targets on the same line as the condition get no mark.',
     'Show branch coverage (half-filled mark when one side of a condition never ran)'));

{ TAtlasBranchStrings }

class function TAtlasBranchStrings.Text(AId: TAtlasBranchTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasBranchStrings.Title(AGlyph: TAtlasTestBranchGlyph): string;
begin
  Result := Text(TAtlasBranchTextId.TipHalf);
  if AGlyph = TAtlasTestBranchGlyph.Hollow then
  begin
    Result := Text(TAtlasBranchTextId.TipHollow);
  end;
end;

class function TAtlasBranchStrings.SideText(const AGap: TAtlasBranchGap): string;
begin
  case AGap.Side of
    TAtlasBranchSide.ThenPart:
      Result := Text(TAtlasBranchTextId.SideThen);
    TAtlasBranchSide.ElsePart:
      begin
        Result := Text(TAtlasBranchTextId.SideElse);
        if AGap.Implicit then
        begin
          Result := Text(TAtlasBranchTextId.SideElseImplicit);
        end;
      end;
    TAtlasBranchSide.CasePart:
      Result := Text(TAtlasBranchTextId.SideCase);
    TAtlasBranchSide.CaseElsePart:
      Result := Text(TAtlasBranchTextId.SideCaseElse);
  else
    Result := Text(TAtlasBranchTextId.SideBody);
  end;
end;

end.
