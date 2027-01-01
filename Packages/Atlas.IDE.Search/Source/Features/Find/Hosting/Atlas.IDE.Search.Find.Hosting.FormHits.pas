/// <summary>Treffer in Formulardateien als eigene Meldungen im Reiter „Atlas-Suche“.</summary>
/// <remarks>
/// Treffer in Formulardateien (#2291) im Reiter „Atlas-Suche“: Je Treffer in einer .dfm/.fmx eine eigene Meldung
/// „Kunden.dfm(17): grdDaten · Columns[1].FieldName = 'Kunde'“ (Komponente und Eigenschaft aus IAtlasFormPlaces).
/// Doppelklick zeigt die Komponente im Designer über IAtlasFormLocate (Atlas.IDE.Base.Foundation.FormLocate, stellt
/// das Modul Designer bereit); Umschalt+Doppelklick, ohne Modul oder wenn der Designer sie nicht findet, öffnet Atlas
/// den Text an der Zeile (TAtlasSearchFormHitMessage). Abschaltbar über search.formHitsInDesigner. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.FormHits;

interface

uses
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.MessageList;

type
  /// <summary>Treffer in Formulardateien als Zeilen im Reiter „Atlas-Suche“.</summary>
  TAtlasIdeSearchFormHits = class
  public
    /// <summary>Treffer von AFileName als Formular-Treffer listen? Einstellung an und .dfm/.fmx.</summary>
    class function Applies(const AFileName: string): Boolean; static;
    /// <summary>Treffer einer Formulardatei als eigene Meldungen in den Reiter von AMessages.</summary>
    class procedure AddFile(AMessages: TAtlasIdeSearchMessages; const AHits: TAtlasFileHits;
      const AEntries: TArray<TAtlasSearchEntry>); static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.Hosting.FormHitMessage,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Hosting.Settings;

{ TAtlasIdeSearchFormHits }

class function TAtlasIdeSearchFormHits.Applies(const AFileName: string): Boolean;
begin
  Result := TAtlasFindSettings.Current.SearchFormHitsInDesigner and (FindFormPlaces <> nil) and
    FindFormPlaces.IsFormFile(AFileName);
end;

class procedure TAtlasIdeSearchFormHits.AddFile(AMessages: TAtlasIdeSearchMessages; const AHits: TAtlasFileHits;
  const AEntries: TArray<TAtlasSearchEntry>);
var
  mEntry: TAtlasSearchEntry;
  mPlace: TAtlasFormPlace;
  mLineText, mText: string;
begin
  for mEntry in AEntries do
  begin
    mPlace := FindFormPlaces.PlaceAt(AHits.Lines, mEntry.Line);
    mLineText := mEntry.Text;
    if (mEntry.Line >= 1) and (mEntry.Line <= Length(AHits.Lines)) then
    begin
      mLineText := AHits.Lines[mEntry.Line - 1];
    end;
    mText := FindFormPlaces.HitText(mPlace, mLineText);
    AMessages.AddCustom(TAtlasSearchFormHitMessage.Create(AHits.FileName, mEntry.Line, mEntry.Column,
      TAtlasSearchFormHitMessage.Caption(AHits.FileName, mEntry.Line, mText), mPlace) as IOTACustomMessage,
      TAtlasSearchListLine.Hit(AHits.FileName, mText, mEntry.Line, mEntry.Column, -1));
  end;
end;

end.
