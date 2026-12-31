/// <summary>Texte des Hinweises „N offene Issues erwähnen diese Unit“ hinter der unit-Zeile.</summary>
/// <remarks>
/// Für den Hinweis aus issues.counts.editor (#2440). Eigene kleine Unit: Der
/// Zeichner braucht nur diesen einen Satz.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.UnitCountTexts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Counts;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte des Hinweises.</summary>
  TAtlasUnitCountTextId = (HintOne, HintMany);
{$SCOPEDENUMS OFF}

  /// <summary>Bildet den Hinweis in der Sprache der Oberfläche.</summary>
  TAtlasUnitCountStrings = class
  public
    /// <summary>„⚑ 3 offene Issues erwähnen diese Unit · ATL-1, ATL-2, …“; „…“, wenn ACount mehr Issues zählt, als der
    /// Hinweis nennt.</summary>
    class function HintText(const ACount: TAtlasMentionCount): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.UnitCounts;

const
  /// <summary>Zeichen vor dem Hinweis (Fahne).</summary>
  cFlag = #$2691;
  /// <summary>Texte je Sprache; „%d“ ist die Anzahl.</summary>
  cTexts: array[TAtlasLanguage, TAtlasUnitCountTextId] of string = (
    ('%d offenes Issue erwähnt diese Unit',
     '%d offene Issues erwähnen diese Unit'),
    ('%d open issue mentions this unit',
     '%d open issues mention this unit'));

{ TAtlasUnitCountStrings }

class function TAtlasUnitCountStrings.HintText(const ACount: TAtlasMentionCount): string;
var
  mId: TAtlasUnitCountTextId;
  mKeys: TArray<string>;
begin
  mId := TAtlasUnitCountTextId.HintMany;
  if ACount.Count = 1 then
  begin
    mId := TAtlasUnitCountTextId.HintOne;
  end;
  Result := cFlag + ' ' + Format(cTexts[TAtlasStrings.Language, mId], [ACount.Count]);
  mKeys := Copy(ACount.Keys, 0, Min(cAtlasUnitCountKeys, ACount.Count));
  if Length(mKeys) = 0 then
  begin
    Exit;
  end;
  Result := Result + ' · ' + string.Join(', ', mKeys);
  if Length(mKeys) < ACount.Count then
  begin
    Result := Result + ', …';
  end;
end;

end.
