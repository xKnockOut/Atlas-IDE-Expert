/// <summary>Dienste des Features Marks für die Shell, einmal je Anmeldung des Moduls.</summary>
/// <remarks>
/// Erfüllt IAtlasMarksServices: erzeugt die Dienste aus Atlas.IDE.Bookmarks.Marks.Internals und verbindet sie. Die
/// Shell hält die Dienste nur über ihre Verträge. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Providers.Services;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteActions,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteHandoff,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.QuickService,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupService;

type
  /// <summary>Alle Dienste des Features, miteinander verbunden.</summary>
  TAtlasMarksServices = class(TInterfacedObject, IAtlasMarksServices)
  private
    /// <summary>Persönliche Notizen.</summary>
    FNotes: IAtlasNotes;
    /// <summary>Notizen bestätigen, anheften, umziehen.</summary>
    FNoteActions: IAtlasNoteActionService;
    /// <summary>Notizen weitergeben.</summary>
    FNoteHandoff: IAtlasNoteHandoffService;
    /// <summary>Benannte Lesezeichen.</summary>
    FBookmarks: IAtlasBookmarkService;
    /// <summary>Schnelle Lesezeichen.</summary>
    FQuick: IAtlasQuickBookmarkService;
    /// <summary>Lesezeichengruppen.</summary>
    FGroups: IAtlasMarkGroupService;
    /// <summary>Ortsstapel.</summary>
    FPlaces: IAtlasPlaceStack;
    /// <summary>Code-Rundgänge.</summary>
    FTours: IAtlasTours;
    /// <summary>Zugang der Oberfläche.</summary>
    FAccess: IAtlasMarksAccess;
  public
    /// <summary>Erzeugt die Dienste; sie laufen erst nach ihrem Start.</summary>
    constructor Create;
    /// <inheritdoc/>
    function Notes: IAtlasNotes;
    /// <inheritdoc/>
    function NoteActions: IAtlasNoteActions;
    /// <inheritdoc/>
    function NoteHandoff: IAtlasNoteHandoff;
    /// <inheritdoc/>
    function Bookmarks: IAtlasBookmarks;
    /// <inheritdoc/>
    function Quick: IAtlasQuickBookmarks;
    /// <inheritdoc/>
    function Groups: IAtlasMarkGroups;
    /// <inheritdoc/>
    function Places: IAtlasPlaceStack;
    /// <inheritdoc/>
    function Tours: IAtlasTours;
    /// <inheritdoc/>
    function Access: IAtlasMarksAccess;
    /// <inheritdoc/>
    procedure UsePathRoots(const ARoots: TArray<TPair<string, string>>);
    /// <inheritdoc/>
    procedure OwnSettings(const AScope: IAtlasModuleScope);
  end;

implementation

uses
  Atlas.IDE.Bookmarks.Marks.Internals.Access,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteReminderService,
  Atlas.IDE.Bookmarks.Marks.Internals.NoteService,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths,
  Atlas.IDE.Bookmarks.Marks.Internals.PlaceService,
  Atlas.IDE.Bookmarks.Marks.Internals.Settings,
  Atlas.IDE.Bookmarks.Marks.Internals.TourService;

{ TAtlasMarksServices }

constructor TAtlasMarksServices.Create;
begin
  inherited Create;
  FNoteActions := TAtlasIdeNoteActions.Create;
  FNoteHandoff := TAtlasIdeNoteHandoff.Create;
  FNotes := TAtlasIdeNotes.Create(FNoteActions, FNoteHandoff, TAtlasIdeNoteReminders.Create as IAtlasNoteReminders);
  FBookmarks := TAtlasIdeBookmarks.Create;
  FQuick := TAtlasIdeQuickBookmarks.Create(FBookmarks);
  FGroups := TAtlasIdeBookmarkGroups.Create(FBookmarks);
  FPlaces := TAtlasIdePlaceStack.Create;
  FTours := TAtlasIdeTours.Create;
  FAccess := TAtlasMarksAccess.Create(FBookmarks, FQuick, FGroups);
end;

function TAtlasMarksServices.Notes: IAtlasNotes;
begin
  Result := FNotes;
end;

function TAtlasMarksServices.NoteActions: IAtlasNoteActions;
begin
  Result := FNoteActions;
end;

function TAtlasMarksServices.NoteHandoff: IAtlasNoteHandoff;
begin
  Result := FNoteHandoff;
end;

function TAtlasMarksServices.Bookmarks: IAtlasBookmarks;
begin
  Result := FBookmarks;
end;

function TAtlasMarksServices.Quick: IAtlasQuickBookmarks;
begin
  Result := FQuick;
end;

function TAtlasMarksServices.Groups: IAtlasMarkGroups;
begin
  Result := FGroups;
end;

function TAtlasMarksServices.Places: IAtlasPlaceStack;
begin
  Result := FPlaces;
end;

function TAtlasMarksServices.Tours: IAtlasTours;
begin
  Result := FTours;
end;

function TAtlasMarksServices.Access: IAtlasMarksAccess;
begin
  Result := FAccess;
end;

procedure TAtlasMarksServices.UsePathRoots(const ARoots: TArray<TPair<string, string>>);
begin
  TAtlasMarkPaths.Use(ARoots);
end;

procedure TAtlasMarksServices.OwnSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasMarksSettings.AddRule);
end;

end.
