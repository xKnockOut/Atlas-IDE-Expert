/// <summary>Einstellungen der Unterstreichung neu zugewiesener Variablen: Arten, Linienstil und Farbe.</summary>
/// <remarks>
/// Einstellungen der Unterstreichung neu zugewiesener Variablen (#712):
/// - highlight.reassigned.targets: kommagetrennte Arten (locals, loopVars,
///   valueParams, varParams, fields; Vorgabe "locals,valueParams"); unbekannte
///   fallen weg, die Reihenfolge ist fest. Dieselben Namen versteht der Server
///   (atlas.server.reassigned).
/// - highlight.reassigned.style: dotted, solid oder wavy.
/// - highlight.reassigned.color: theme (Akzentfarbe des Themas) oder #RRGGBB.
/// Liegt bei den Einstellungen, damit der Parser ohne den Editor-Kern auskommt;
/// Antwort und Zeichnen rechnet Atlas.IDE.Editor.Reassigned.Internals.Marks.
/// </remarks>
unit Atlas.Plugin.Settings.Reassigned;

interface

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Settings.Contract;

type
  /// <summary>Die Aufzählungen liegen in Atlas.Plugin.Settings.Contract.</summary>
  TAtlasReassignedTarget = Atlas.Plugin.Settings.Contract.TAtlasReassignedTarget;
  TAtlasReassignedStyle = Atlas.Plugin.Settings.Contract.TAtlasReassignedStyle;
  TAtlasReassignedTargets = Atlas.Plugin.Settings.Contract.TAtlasReassignedTargets;

  TAtlasReassignedNames = class
  public const
    cDefaultTargets = [TAtlasReassignedTarget.Locals, TAtlasReassignedTarget.ValueParams];
    cStyles: array[TAtlasReassignedStyle] of string = ('dotted', 'solid', 'wavy');
    cThemeColor = 'theme';
  public
    /// <summary>Name der Art ATarget, wie er in der Einstellung steht.</summary>
    class function TargetName(ATarget: TAtlasReassignedTarget): string; static;
    /// <summary>Art zum Namen AName (ohne Groß-/Kleinschreibung); False, wenn der Name unbekannt ist.</summary>
    class function TryTarget(const AName: string; out ATarget: TAtlasReassignedTarget): Boolean; static;
    /// <summary>Arten aus dem kommagetrennten Text AText; unbekannte Namen fallen weg.</summary>
    class function ParseTargets(const AText: string): TAtlasReassignedTargets; static;
    /// <summary>Arten ATargets als kommagetrennter Text in fester Reihenfolge.</summary>
    class function TargetsText(ATargets: TAtlasReassignedTargets): string; static;
    /// <summary>Bekannte Namen in fester Reihenfolge, ohne Doppelte.</summary>
    class function NormalizeTargets(const AText: string): string; static;
    /// <summary>Art der Linie; unbekannt = dotted.</summary>
    class function StyleOf(const AText: string): TAtlasReassignedStyle; static;
    /// <summary>Eigene Farbe aus #RRGGBB; False bei theme oder unlesbarem Wert (dann gilt die Themenfarbe).</summary>
    class function TryColor(const AText: string; out AColor: TAtlasColor): Boolean; static;
    /// <summary>theme oder #RRGGBB in Großbuchstaben; Unlesbares wird theme.</summary>
    class function NormalizeColor(const AText: string): string; static;
  end;

implementation

uses
  System.SysUtils;

const
  cTargetNames: array[TAtlasReassignedTarget] of string = ('locals', 'loopVars', 'valueParams', 'varParams',
    'fields');

{ TAtlasReassignedNames }

class function TAtlasReassignedNames.TargetName(ATarget: TAtlasReassignedTarget): string;
begin
  Result := cTargetNames[ATarget];
end;

class function TAtlasReassignedNames.TryTarget(const AName: string; out ATarget: TAtlasReassignedTarget): Boolean;
var
  mTarget: TAtlasReassignedTarget;
begin
  for mTarget := Low(TAtlasReassignedTarget) to High(TAtlasReassignedTarget) do
  begin
    if SameText(Trim(AName), cTargetNames[mTarget]) then
    begin
      ATarget := mTarget;
      Exit(True);
    end;
  end;
  ATarget := TAtlasReassignedTarget.Locals;
  Result := False;
end;

class function TAtlasReassignedNames.ParseTargets(const AText: string): TAtlasReassignedTargets;
var
  mPart: string;
  mTarget: TAtlasReassignedTarget;
begin
  Result := [];
  for mPart in AText.Split([',', ';', ' ']) do
  begin
    if TryTarget(mPart, mTarget) then
    begin
      Include(Result, mTarget);
    end;
  end;
end;

class function TAtlasReassignedNames.TargetsText(ATargets: TAtlasReassignedTargets): string;
var
  mTarget: TAtlasReassignedTarget;
begin
  Result := '';
  for mTarget := Low(TAtlasReassignedTarget) to High(TAtlasReassignedTarget) do
  begin
    if mTarget in ATargets then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + cTargetNames[mTarget];
    end;
  end;
end;

class function TAtlasReassignedNames.NormalizeTargets(const AText: string): string;
begin
  Result := TargetsText(ParseTargets(AText));
end;

class function TAtlasReassignedNames.StyleOf(const AText: string): TAtlasReassignedStyle;
var
  mStyle: TAtlasReassignedStyle;
begin
  for mStyle := Low(TAtlasReassignedStyle) to High(TAtlasReassignedStyle) do
  begin
    if SameText(Trim(AText), cStyles[mStyle]) then
    begin
      Exit(mStyle);
    end;
  end;
  Result := TAtlasReassignedStyle.Dotted;
end;

class function TAtlasReassignedNames.TryColor(const AText: string; out AColor: TAtlasColor): Boolean;
begin
  Result := TAtlasColorMath.TryFromHex(Trim(AText), AColor);
end;

class function TAtlasReassignedNames.NormalizeColor(const AText: string): string;
var
  mColor: TAtlasColor;
begin
  if TryColor(AText, mColor) then
  begin
    Result := TAtlasColorMath.ToHex(mColor);
  end
  else
  begin
    Result := cThemeColor;
  end;
end;

end.
