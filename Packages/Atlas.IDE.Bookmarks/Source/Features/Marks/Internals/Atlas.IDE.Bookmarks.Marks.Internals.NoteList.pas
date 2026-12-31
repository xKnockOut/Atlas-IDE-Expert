/// <summary>Liste der Notizen im Ergebnisfenster: Gruppen je Datei, Verwaiste und Fällige als allgemeine
/// Liste.</summary>
/// <remarks>
/// Liste der Notizen (#545) im Ergebnisfenster: macht aus den Gruppen eines
/// Notizbuchs eine allgemeine Liste mit Kennungen (TAtlasResultsItemList aus dem
/// Vertrag von Base, #1455), damit das Ergebnisfenster die Notizen nicht kennen muss. Je Datei eine
/// Gruppe „Kunde.pas (2)“ mit Einträgen „42: Titel“, verwaiste am Ende als
/// „Verwaist (1)“ mit „Kunde.pas, Zeile 42: Titel“; fällige Notizen (#2553) vorn als „Fällig (1)“ mit
/// „Kunde.pas, Zeile 42: Titel“. Dateien stehen mit gekürztem Pfad (#3337, TAtlasMarkPaths.Short); eine Notiz, deren
/// Zeile fehlt, trägt „· Zeile geändert“ (#3334).</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.NoteList;

interface

uses
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteStore;

type
  TAtlasNotesList = class
  public const
    /// <summary>Besitzer der Liste im Ergebnisfenster.</summary>
    cOwner = 'notes';
  public
    /// <summary>Gruppe: "C:\P\Kunde.pas (2)", "Verwaist (1)" bzw. "Fällig (1)".</summary>
    class function GroupText(const AGroup: TAtlasNoteGroup): string; static;
    /// <summary>Eintrag: "42: Titel" bzw. mit Datei (verwaist, fällig) "C:\P\Kunde.pas, Zeile 42: Titel"; dahinter
    /// "· Zeile geändert", bis die Zeile bestätigt ist.</summary>
    class function NoteText(const ANote: TAtlasNote; AWithFile: Boolean): string; static;
    /// <summary>Liste für das Ergebnisfenster; ASelectId: diese Notiz wählen ('' = die erste).</summary>
    class function Build(const ATitle: string; const AGroups: TArray<TAtlasNoteGroup>; const ASelectId: string;
      const AOnEdit, AOnDelete: TAtlasResultsItemAction): TAtlasResultsItemList; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts;

{ TAtlasNotesList }

class function TAtlasNotesList.GroupText(const AGroup: TAtlasNoteGroup): string;
begin
  if AGroup.Due then
  begin
    Result := Format(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesDueGroup), [Length(AGroup.Notes)]);
  end
  else if AGroup.Orphaned then
  begin
    Result := Format(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesOrphanGroup), [Length(AGroup.Notes)]);
  end
  else
  begin
    Result := Format('%s (%d)', [TAtlasMarkPaths.Short(AGroup.FileName), Length(AGroup.Notes)]);
  end;
end;

class function TAtlasNotesList.NoteText(const ANote: TAtlasNote; AWithFile: Boolean): string;
begin
  if AWithFile then
  begin
    Result := Format(TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesOrphanEntry),
      [TAtlasMarkPaths.Short(ANote.FileName), ANote.Line + 1, ANote.Title]);
  end
  else
  begin
    Result := Format('%d: %s', [ANote.Line + 1, ANote.Title]);
  end;
  if ANote.LineChanged and not ANote.Orphaned then
  begin
    Result := Result + ' · ' + TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesLineChanged);
  end;
end;

class function TAtlasNotesList.Build(const ATitle: string; const AGroups: TArray<TAtlasNoteGroup>;
  const ASelectId: string; const AOnEdit, AOnDelete: TAtlasResultsItemAction): TAtlasResultsItemList;
var
  mGroup: TAtlasNoteGroup;
  mNote: TAtlasNote;
  mItemGroup: TAtlasResultsItemGroup;
  mItem: TAtlasResultsItem;
begin
  Result := Default(TAtlasResultsItemList);
  Result.Owner := cOwner;
  Result.Title := ATitle;
  Result.SelectId := ASelectId;
  Result.EditCaption := TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesEdit);
  Result.DeleteCaption := TAtlasMarksTexts.Text(TAtlasMarksTextId.NotesDelete);
  Result.OnEdit := AOnEdit;
  Result.OnDelete := AOnDelete;
  for mGroup in AGroups do
  begin
    mItemGroup := Default(TAtlasResultsItemGroup);
    mItemGroup.Caption := GroupText(mGroup);
    mItemGroup.FileName := mGroup.FileName;
    for mNote in mGroup.Notes do
    begin
      mItem := Default(TAtlasResultsItem);
      mItem.Id := mNote.Id;
      mItem.Caption := NoteText(mNote, mGroup.Orphaned or mGroup.Due);
      mItem.FileName := mNote.FileName;
      mItem.Line := mNote.Line;
      mItemGroup.Items := mItemGroup.Items + [mItem];
    end;
    Result.Groups := Result.Groups + [mItemGroup];
  end;
end;

end.
