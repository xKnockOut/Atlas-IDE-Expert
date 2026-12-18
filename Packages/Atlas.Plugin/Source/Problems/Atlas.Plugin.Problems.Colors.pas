/// <summary>Farbe eines Problems für Wellenlinie, Hover-Tooltip und Fenster „Atlas-Prüfung“.</summary>
/// <remarks>
/// Farbe eines Problems: eine Stelle für Wellenlinie im Editor und
/// Problemzeile im Hover-Tooltip. Fehler, Warnung, Info nach Schweregrad,
/// Hinweise gedämpft; blasse Probleme (Text seither geändert) mit AtlasMixFaded
/// über der Fläche gemischt. Eigene Unit, damit Contract frei von Style bleibt.
/// Fenster „Atlas-Prüfung“ (#1108): Text und Symbole nicht geöffneter Units
/// ausgegraut (Text mit mindestens 4,5 : 1 Kontrast, Symbole aufgehellt in
/// derselben Form), Zeilen der aktiven Unit leicht in Akzentfarbe hinterlegt.
/// Neu dazugekommene Befunde kurz in Warnfarbe hinterlegt, ebenso je Thema.
/// </remarks>
unit Atlas.Plugin.Problems.Colors;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Problems.Contract;

/// <summary>Farbe von AProblem in den Rollen AColors; blasse Probleme abgeschwächt.</summary>
function ProblemColor(const AColors: TAtlasColors; const AProblem: TAtlasProblem): TAtlasColor;

const
  /// <summary>Mindestkontrast ausgegrauter Zeilen (WCAG AA).</summary>
  cAtlasDimmedMinContrast = 4.5;
  /// <summary>Anteil des Textes über der Fläche für ausgegraute Zeilen, bevor der Kontrast nachgezogen wird.</summary>
  cAtlasMixDimmedText = 0.55;
  /// <summary>Anteil der Symbolfarbe über der Fläche für ausgegraute Symbole.</summary>
  cAtlasMixDimmedIcon = 0.45;
  /// <summary>Anteil des Akzents über der Fläche für die angepinnte aktive Unit (hell etwa #EEF4FB).</summary>
  cAtlasMixPinned = 0.07;
  /// <summary>Anteil der Warnfarbe über der Fläche für neu dazugekommene Befunde.</summary>
  cAtlasMixNew = 0.2;

/// <summary>Text einer ausgegrauten Zeile: AText zur Fläche ABack hin gemischt, aber mit mindestens 4,5 : 1
/// Kontrast.</summary>
function DimmedTextColor(AText, ABack: TAtlasColor): TAtlasColor;
/// <summary>Symbol einer ausgegrauten Zeile: AIcon zur Fläche hin aufgehellt bzw. abgedunkelt.</summary>
function DimmedIconColor(AIcon, ABack: TAtlasColor): TAtlasColor;
/// <summary>Hintergrund der angepinnten aktiven Unit auf der Fläche ABack.</summary>
function PinnedBackColor(ABack: TAtlasColor): TAtlasColor;
/// <summary>Hintergrund eines neu dazugekommenen Befunds auf der Fläche ABack (hell wie dunkel lesbar).</summary>
function NewBackColor(ABack: TAtlasColor): TAtlasColor;

implementation

function ProblemColor(const AColors: TAtlasColors; const AProblem: TAtlasProblem): TAtlasColor;
begin
  case AProblem.Severity of
    TAtlasProblemSeverity.Error:
      Result := AColors.Error;
    TAtlasProblemSeverity.Warning:
      Result := AColors.Warn;
    TAtlasProblemSeverity.Information:
      Result := AColors.Accent;
  else
    Result := AColors.Muted;
  end;
  if AProblem.Stale then
  begin
    Result := TAtlasColorMath.Mix(Result, AColors.Surface, cAtlasMixFaded);
  end;
end;

function DimmedTextColor(AText, ABack: TAtlasColor): TAtlasColor;
const
  // Schrittweite beim Annähern an den vollen Text bzw. beim Verstärken; höchstens so viele Verstärkungen.
  cStep = 0.05;
  cMaxSteps = 20;
var
  mAlpha: Double;
  mSteps: Integer;
begin
  mAlpha := cAtlasMixDimmedText;
  Result := TAtlasColorMath.Mix(AText, ABack, mAlpha);
  // Schrittweise zurück zum vollen Text, bis der Kontrast reicht; der volle Text ist die Untergrenze.
  while (TAtlasColorMath.Contrast(Result, ABack) < cAtlasDimmedMinContrast) and (mAlpha < 1) do
  begin
    mAlpha := mAlpha + cStep;
    if mAlpha > 1 then
    begin
      mAlpha := 1;
    end;
    Result := TAtlasColorMath.Mix(AText, ABack, mAlpha);
  end;
  // Schon der volle Text ist zu blass (manche Themen): vom Hintergrund weg verstärken.
  mSteps := 0;
  while (TAtlasColorMath.Contrast(Result, ABack) < cAtlasDimmedMinContrast) and (mSteps < cMaxSteps) do
  begin
    if TAtlasColorMath.IsDark(ABack) then
    begin
      Result := TAtlasColorMath.Lighten(Result, cStep);
    end
    else
    begin
      Result := TAtlasColorMath.Darken(Result, cStep);
    end;
    Inc(mSteps);
  end;
end;

function DimmedIconColor(AIcon, ABack: TAtlasColor): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(AIcon, ABack, cAtlasMixDimmedIcon);
end;

function PinnedBackColor(ABack: TAtlasColor): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(TAtlasColors.ForBackground(ABack).Accent, ABack, cAtlasMixPinned);
end;

function NewBackColor(ABack: TAtlasColor): TAtlasColor;
begin
  Result := TAtlasColorMath.Mix(TAtlasColors.ForBackground(ABack).Warn, ABack, cAtlasMixNew);
end;

end.
