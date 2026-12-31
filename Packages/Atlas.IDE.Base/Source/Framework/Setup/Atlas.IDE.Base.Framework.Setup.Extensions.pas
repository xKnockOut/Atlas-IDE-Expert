/// <summary>Überschneidungen mit anderen Erweiterungen der IDE: welche Anzeigen von Atlas eine geladene Erweiterung
/// auch zeichnet.</summary>
/// <remarks>
/// Überschneidungen mit anderen Erweiterungen der IDE (#3380): Welche Anzeigen
/// von Atlas eine geladene Erweiterung ebenfalls zeichnet, erkannt am Namen
/// ihres Packages bzw. ihrer DLL (ohne Version und Pfad). Atlas schaltet nichts
/// Fremdes ab und liest keine Einstellungen anderer Erweiterungen; ob deren
/// Funktion an ist, weiß es nicht. Die Einrichtung zeigt die Liste darum als
/// Hinweis („eins abschalten“), nicht als offenen Punkt.
/// </remarks>
unit Atlas.IDE.Base.Framework.Setup.Extensions;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Anzeige, die Atlas selbst zeichnet und eine andere Erweiterung auch.</summary>
  TAtlasOwnDisplay = (Guides, Brackets, Completion);
  /// <summary>Eine Überschneidung: Erweiterung und Funktion.</summary>
  TAtlasExtensionOverlap = (CnPackStructure, CnPackBrackets, CnPackCompletion, MmxStructure, CastaliaCompletion,
    CodeInsightPlusCompletion);
{$SCOPEDENUMS OFF}
  TAtlasOwnDisplays = set of TAtlasOwnDisplay;

  TAtlasExtensionOverlaps = class
  public
    /// <summary>Überschneidungen der geladenen Module AModules (volle Pfade oder Namen) mit den Anzeigen AOwn,
    /// die Atlas gerade zeichnet; in der Reihenfolge von TAtlasExtensionOverlap, jede höchstens einmal.</summary>
    class function Find(const AModules: TArray<string>; AOwn: TAtlasOwnDisplays): TArray<TAtlasExtensionOverlap>;
      static;
  end;

implementation

uses
  System.SysUtils;

type
  TKnownOverlap = record
    Prefix: string;
    Display: TAtlasOwnDisplay;
  end;

const
  // Anfang des Modulnamens (CnWizards_D120.dll, MMX_Delphi13.dll, Castalia…bpl) und die Atlas-Anzeige, die
  // dieselbe Funktion der Erweiterung doppelt.
  cKnown: array[TAtlasExtensionOverlap] of TKnownOverlap = (
    (Prefix: 'CnWizards'; Display: TAtlasOwnDisplay.Guides),
    (Prefix: 'CnWizards'; Display: TAtlasOwnDisplay.Brackets),
    (Prefix: 'CnWizards'; Display: TAtlasOwnDisplay.Completion),
    (Prefix: 'MMX'; Display: TAtlasOwnDisplay.Guides),
    (Prefix: 'Castalia'; Display: TAtlasOwnDisplay.Completion),
    (Prefix: 'CodeInsightPlus'; Display: TAtlasOwnDisplay.Completion));

/// <summary>Name ohne Pfad; trennt an \ und /, auf jeder Plattform gleich (ExtractFileName trennt unter Windows nur
/// an \, unter Linux nur an /).</summary>
function ModuleName(const AModule: string): string;
var
  mIndex: Integer;
begin
  mIndex := AModule.LastDelimiter('\/');
  Result := AModule.Substring(mIndex + 1);
end;

/// <summary>Ein Modul in AModules beginnt (ohne Pfad) mit APrefix.</summary>
function Loaded(const AModules: TArray<string>; const APrefix: string): Boolean;
var
  mModule: string;
begin
  Result := False;
  for mModule in AModules do
  begin
    if ModuleName(mModule).StartsWith(APrefix, True) then
    begin
      Result := True;
    end;
  end;
end;

{ TAtlasExtensionOverlaps }

class function TAtlasExtensionOverlaps.Find(const AModules: TArray<string>;
  AOwn: TAtlasOwnDisplays): TArray<TAtlasExtensionOverlap>;
var
  mOverlap: TAtlasExtensionOverlap;
  mFound: array[TAtlasExtensionOverlap] of Boolean;
  mCount: Integer;
begin
  mCount := 0;
  for mOverlap := Low(TAtlasExtensionOverlap) to High(TAtlasExtensionOverlap) do
  begin
    mFound[mOverlap] := (cKnown[mOverlap].Display in AOwn) and Loaded(AModules, cKnown[mOverlap].Prefix);
    if mFound[mOverlap] then
    begin
      Inc(mCount);
    end;
  end;
  Result := nil;
  SetLength(Result, mCount);
  mCount := 0;
  for mOverlap := Low(TAtlasExtensionOverlap) to High(TAtlasExtensionOverlap) do
  begin
    if mFound[mOverlap] then
    begin
      Result[mCount] := mOverlap;
      Inc(mCount);
    end;
  end;
end;

end.
