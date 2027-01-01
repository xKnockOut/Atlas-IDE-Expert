/// <summary>Reihenfolge und Suche der Code-Aktionen (#399, #663, #621) ohne Fenster und Server.</summary>
unit Atlas.IDE.Editor.CodeActions.Internals.Ranking;

interface

uses
  Atlas.Plugin.Lsp.Contract.CodeActions;

type
  /// <summary>Ordnet Code-Aktionen für die Auswahl und findet eine nach ihrer Kennung.</summary>
  TAtlasCodeActionRanking = record
  public
    /// <summary>Bevorzugte zuerst, sonst die Reihenfolge des Servers; gesperrte am Ende, wählen nennt den Grund.
    /// </summary>
    class function Ordered(const AFound: TArray<TLspCodeAction>): TArray<TLspCodeAction>; static;
    /// <summary>Erste nicht gesperrte Aktion mit der Kennung ATag (ohne Groß-/Kleinschreibung); False ohne.</summary>
    class function FindTagged(const AFound: TArray<TLspCodeAction>; const ATag: string;
      out AAction: TLspCodeAction): Boolean; static;
    /// <summary>Kennung einer Aktion an uses-Einträgen (uses.remove, uses.removeAll, uses.move)?</summary>
    class function IsUsesTag(const ATag: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  /// <summary>Kennungen der Aktionen an uses-Einträgen (uses.remove, uses.removeAll, uses.move).</summary>
  cUsesTagPrefix = 'uses.';

/// <summary>Rang einer Aktion in der Liste: 0 bevorzugt, 1 übrige, 2 gesperrt (Hinweis statt Aktion, #663).</summary>
function ActionRank(const AAction: TLspCodeAction): Integer;
begin
  if AAction.Disabled <> '' then
  begin
    Result := 2;
  end
  else if AAction.Preferred then
  begin
    Result := 0;
  end
  else
  begin
    Result := 1;
  end;
end;

{ TAtlasCodeActionRanking }

class function TAtlasCodeActionRanking.Ordered(const AFound: TArray<TLspCodeAction>): TArray<TLspCodeAction>;
var
  mRank: Integer;
  mAction: TLspCodeAction;
begin
  Result := nil;
  for mRank := 0 to 2 do
  begin
    for mAction in AFound do
    begin
      if ActionRank(mAction) = mRank then
      begin
        Result := Result + [mAction];
      end;
    end;
  end;
end;

class function TAtlasCodeActionRanking.FindTagged(const AFound: TArray<TLspCodeAction>; const ATag: string;
  out AAction: TLspCodeAction): Boolean;
var
  mAction: TLspCodeAction;
begin
  AAction := Default(TLspCodeAction);
  Result := False;
  for mAction in AFound do
  begin
    if SameText(mAction.Tag, ATag) and (mAction.Disabled = '') then
    begin
      AAction := mAction;
      Exit(True);
    end;
  end;
end;

class function TAtlasCodeActionRanking.IsUsesTag(const ATag: string): Boolean;
begin
  Result := StartsStr(cUsesTagPrefix, ATag);
end;

end.
