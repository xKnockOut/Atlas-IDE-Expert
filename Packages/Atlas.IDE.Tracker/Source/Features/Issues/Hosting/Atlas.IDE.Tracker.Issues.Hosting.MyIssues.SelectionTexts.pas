/// <summary>Texte der Auswahl in „Meine Issues“ (#3804): Leiste, Hinweise an den Zeilen, Fußzeile.</summary>
/// <remarks>Deutsch und Englisch in derselben Reihenfolge; ohne Steuerelement, damit Tests sie lesen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.MyIssues.SelectionTexts;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Hosting.MyIssues.Selection;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Auswahl.</summary>
  TAtlasIssuesPickTextId = (Choose, ChooseHint, CountOne, CountMany, AllHits, AllHitsCount, FirstHits, AllHitsHint,
    Loading, Command, CommandHint, Finish, FinishHint, Locked, NoCommand, FooterAll, FooterFirst, FooterHiddenOne,
    FooterHiddenMany);
{$SCOPEDENUMS OFF}

  /// <summary>Texte zum Stand der Auswahl.</summary>
  TAtlasIssuesPickStrings = class
  public
    /// <summary>Text AId.</summary>
    class function Text(AId: TAtlasIssuesPickTextId): string; static;
    /// <summary>„1 Issue ausgewählt“, „3 Issues ausgewählt“.</summary>
    class function CountText(ACount: Integer): string; static;
    /// <summary>„Alle Treffer (37)“; ohne bekannte Anzahl ohne Zahl, bei mehr Treffern, als sich holen lassen, „Die
    /// ersten 100 Treffer“, und solange der Tracker gefragt wird, „Treffer werden geholt …“.</summary>
    class function AllText(const AHits: TAtlasPickHits; ALoading: Boolean): string; static;
    /// <summary>Warum sich die Zeile AIndex nicht auswählen lässt; '' = sie lässt sich.</summary>
    class function LockText(ASelection: TAtlasIssuesSelection; AIndex: Integer): string; static;
    /// <summary>Fußzeile, wenn Ausgewähltes nicht in der Liste steht; '' sonst.</summary>
    class function FooterText(ASelection: TAtlasIssuesSelection): string; static;
    /// <summary>Woher die Auswahl in AView kommt, für den Kopf des Dialogs: Filter der Sprint-Kachel oder Name der
    /// Abfrage; '' bei mehreren Trackern.</summary>
    class function SourceOf(const AView: TAtlasIssuesView): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick;

const
  /// <summary>Alle Texte je Sprache.</summary>
  cTexts: array[TAtlasLanguage, TAtlasIssuesPickTextId] of string = (
    ('Auswählen',
     'Mehrere Issues auswählen und mit einem Befehl ändern',
     '1 Issue ausgewählt',
     '%d Issues ausgewählt',
     'Alle Treffer',
     'Alle Treffer (%d)',
     'Die ersten %d Treffer',
     'Wählt alle Treffer der Abfrage aus, auch die, die hier nicht stehen',
     'Treffer werden geholt …',
     'Befehl …',
     'Befehl für die ausgewählten Issues eingeben; vor dem Ändern fragt Atlas nach',
     'Auswahl beenden',
     'Kästchen ausblenden und die Auswahl vergessen (Esc)',
     'Gehört zu einem anderen Tracker als die Auswahl.',
     'Bei diesem Tracker kann Atlas keine Befehle ausführen.',
     'Die Kachel zeigt die ersten Treffer; ausgewählt sind alle %d.',
     'Die Kachel zeigt die ersten Treffer; ausgewählt sind die ersten %d.',
     '1 ausgewähltes Issue steht nicht in dieser Liste.',
     '%d ausgewählte Issues stehen nicht in dieser Liste.'),
    ('Select',
     'Select several issues and change them with one command',
     '1 issue selected',
     '%d issues selected',
     'All results',
     'All results (%d)',
     'The first %d results',
     'Selects all results of the query, including those not listed here',
     'Fetching results …',
     'Command …',
     'Enter a command for the selected issues; Atlas asks before it changes anything',
     'End selection',
     'Hide the check boxes and forget the selection (Esc)',
     'Belongs to a different tracker than the selection.',
     'Atlas cannot run commands on this tracker.',
     'The tile shows the first results; all %d are selected.',
     'The tile shows the first results; the first %d are selected.',
     '1 selected issue is not in this list.',
     '%d selected issues are not in this list.'));

/// <summary>Text AId mit ACount als Zahl.</summary>
function Counted(AId: TAtlasIssuesPickTextId; ACount: Integer): string;
begin
  Result := Format(TAtlasIssuesPickStrings.Text(AId), [ACount], TFormatSettings.Invariant);
end;

{ TAtlasIssuesPickStrings }

class function TAtlasIssuesPickStrings.Text(AId: TAtlasIssuesPickTextId): string;
begin
  Result := cTexts[TAtlasStrings.Language, AId];
end;

class function TAtlasIssuesPickStrings.CountText(ACount: Integer): string;
begin
  Result := TAtlasStrings.Counted(Text(TAtlasIssuesPickTextId.CountOne), Text(TAtlasIssuesPickTextId.CountMany),
    ACount);
end;

class function TAtlasIssuesPickStrings.AllText(const AHits: TAtlasPickHits; ALoading: Boolean): string;
begin
  if ALoading then
  begin
    Result := Text(TAtlasIssuesPickTextId.Loading);
  end
  else if AHits.Count < 0 then
  begin
    Result := Text(TAtlasIssuesPickTextId.AllHits);
  end
  else if AHits.Count > cAtlasPickMaxHits then
  begin
    Result := Counted(TAtlasIssuesPickTextId.FirstHits, cAtlasPickMaxHits);
  end
  else
  begin
    Result := Counted(TAtlasIssuesPickTextId.AllHitsCount, AHits.Count);
  end;
end;

class function TAtlasIssuesPickStrings.LockText(ASelection: TAtlasIssuesSelection; AIndex: Integer): string;
begin
  Result := '';
  if not ASelection.KnowsCommands(AIndex) then
  begin
    Result := Text(TAtlasIssuesPickTextId.NoCommand);
  end
  else if not ASelection.CanChoose(AIndex) then
  begin
    Result := Text(TAtlasIssuesPickTextId.Locked);
  end;
end;

class function TAtlasIssuesPickStrings.FooterText(ASelection: TAtlasIssuesSelection): string;
var
  mCount, mHidden: Integer;
begin
  Result := '';
  mCount := Length(ASelection.Issues);
  mHidden := ASelection.HiddenCount;
  if mHidden = 0 then
  begin
    Exit;
  end;
  if not ASelection.HasAll then
  begin
    if mHidden = 1 then
    begin
      Result := Text(TAtlasIssuesPickTextId.FooterHiddenOne);
    end
    else
    begin
      Result := Counted(TAtlasIssuesPickTextId.FooterHiddenMany, mHidden);
    end;
  end
  else if mCount >= cAtlasPickMaxHits then
  begin
    // Eine volle Antwort: Dahinter kann es weitere geben.
    Result := Counted(TAtlasIssuesPickTextId.FooterFirst, mCount);
  end
  else
  begin
    Result := Counted(TAtlasIssuesPickTextId.FooterAll, mCount);
  end;
end;

class function TAtlasIssuesPickStrings.SourceOf(const AView: TAtlasIssuesView): string;
begin
  Result := AView.Filter;
  if (Result = '') and (AView.Groups = nil) and not AView.Together.Active and (AView.QueryIndex >= 0) and
    (AView.QueryIndex <= High(AView.Queries)) then
  begin
    Result := AView.Queries[AView.QueryIndex].Name;
  end;
end;

end.
