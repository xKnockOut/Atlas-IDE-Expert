/// <summary>Arten, Auswertungsstufe, Namensfelder und Grenzen der Visualisierer für debug.visualizers.*.</summary>
/// <remarks>
/// Arten und Grenzen der Visualisierer (#835) für debug.visualizers.*: Namen
/// der Arten (types), Auswertungsstufe (evaluation), Namensfelder (nameFields)
/// und die Grenzen von maxLength, timeoutMs und maxImagePixels. Liegt bei den
/// Einstellungen, damit der Parser ohne den Debug-Kern auskommt (sonst
/// Feature-Zyklus Settings -&gt; Debug -&gt; Files/Hover/Lsp -&gt; Settings); die
/// Ersatztexte und Ansichten rechnet Atlas.IDE.Debugger.Debug.Internals.Visualizers.
/// </remarks>
unit Atlas.Plugin.Settings.VisualizerKinds;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Contract.VisualizerKinds;

type
  TAtlasVisualizerKind = Atlas.Plugin.Settings.Contract.VisualizerKinds.TAtlasVisualizerKind;
  TAtlasVisualizerEvaluation = Atlas.Plugin.Settings.Contract.VisualizerKinds.TAtlasVisualizerEvaluation;
  TAtlasVisualizerKinds = Atlas.Plugin.Settings.Contract.VisualizerKinds.TAtlasVisualizerKinds;

  TAtlasVisualizerSettings = class
  public const
    cDefaultMaxLength = 120;
    cMinMaxLength = 20;
    cMaxMaxLength = 2000;
    cDefaultTimeoutMs = 200;
    cMinTimeoutMs = 20;
    cMaxTimeoutMs = 5000;
    cDefaultMaxImagePixels = 4000000;
    cMinMaxImagePixels = 10000;
    cMaxMaxImagePixels = 64000000;
    cAllKinds = [Low(TAtlasVisualizerKind)..High(TAtlasVisualizerKind)];
    cKindNames: array[TAtlasVisualizerKind] of string = ('lists', 'dictionaries', 'dataSets', 'bytes', 'json',
      'colors', 'guid', 'geometry', 'graphics');
    cEvaluationNames: array[TAtlasVisualizerEvaluation] of string = ('fields', 'properties', 'calls');
    cDefaultNameFields = 'Name,Caption,Text';
  public
    /// <summary>Kommagetrennte Arten wie in debug.visualizers.types; unbekannte fallen weg, '' = keine.</summary>
    class function ParseKinds(const AText: string): TAtlasVisualizerKinds; static;
    /// <summary>Arten AKinds als kommagetrennter Text.</summary>
    class function KindsText(AKinds: TAtlasVisualizerKinds): string; static;
    /// <summary>Normalisiert die Liste: bekannte Namen in fester Reihenfolge, Groß-/Kleinschreibung wie oben.</summary>
    class function NormalizeKinds(const AText: string): string; static;
    /// <summary>Auswertungsstufe aus dem Text AText (ohne Groß-/Kleinschreibung); unbekannt = Properties.</summary>
    class function ParseEvaluation(const AText: string): TAtlasVisualizerEvaluation; static;
    /// <summary>Kommagetrennte Feldnamen (debug.visualizers.nameFields), getrimmt, ohne leere und doppelte.</summary>
    class function ParseNameFields(const AText: string): TArray<string>; static;
    /// <summary>Namensfelder aus AText zerlegt und kommagetrennt wieder zusammengesetzt.</summary>
    class function NormalizeNameFields(const AText: string): string; static;
  end;

implementation

{ TAtlasVisualizerSettings }

class function TAtlasVisualizerSettings.ParseKinds(const AText: string): TAtlasVisualizerKinds;
var
  mPart: string;
  mKind: TAtlasVisualizerKind;
begin
  Result := [];
  for mPart in AText.Split([',', ';']) do
  begin
    for mKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
    begin
      if SameText(Trim(mPart), cKindNames[mKind]) then
      begin
        Include(Result, mKind);
      end;
    end;
  end;
end;

class function TAtlasVisualizerSettings.KindsText(AKinds: TAtlasVisualizerKinds): string;
var
  mKind: TAtlasVisualizerKind;
begin
  Result := '';
  for mKind := Low(TAtlasVisualizerKind) to High(TAtlasVisualizerKind) do
  begin
    if mKind in AKinds then
    begin
      if Result <> '' then
      begin
        Result := Result + ',';
      end;
      Result := Result + cKindNames[mKind];
    end;
  end;
end;

class function TAtlasVisualizerSettings.NormalizeKinds(const AText: string): string;
begin
  Result := KindsText(ParseKinds(AText));
end;

class function TAtlasVisualizerSettings.ParseEvaluation(const AText: string): TAtlasVisualizerEvaluation;
var
  mItem: TAtlasVisualizerEvaluation;
begin
  for mItem := Low(TAtlasVisualizerEvaluation) to High(TAtlasVisualizerEvaluation) do
  begin
    if SameText(Trim(AText), cEvaluationNames[mItem]) then
    begin
      Exit(mItem);
    end;
  end;
  Result := TAtlasVisualizerEvaluation.Properties;
end;

class function TAtlasVisualizerSettings.ParseNameFields(const AText: string): TArray<string>;
var
  mPart, mName, mKnown: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mPart in AText.Split([',', ';']) do
  begin
    mName := Trim(mPart);
    if (mName = '') or not IsValidIdent(mName) then
    begin
      Continue;
    end;
    mSeen := False;
    for mKnown in Result do
    begin
      if SameText(mKnown, mName) then
      begin
        mSeen := True;
      end;
    end;
    if not mSeen then
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasVisualizerSettings.NormalizeNameFields(const AText: string): string;
begin
  Result := string.Join(',', ParseNameFields(AText));
end;

end.
