/// <summary>Ortsstapel, Ablauf ohne VCL und OTA: Stelle merken, zur gemerkten Stelle zurück, Statusfeld und
/// Liste.</summary>
/// <remarks>
/// Ortsstapel (#2563), Ablauf ohne VCL und Open Tools API: „Stelle merken“ (keys.placeStack.push) legt die Stelle der
/// Schreibmarke mit umgebender Methode auf den Stapel (Atlas.IDE.Bookmarks.Marks.Internals.PlaceStack), „Zurück zur
/// gemerkten Stelle“ (keys.placeStack.pop) nimmt die oberste und springt hin, auch in geschlossene Dateien; der Sprung
/// landet wie jeder Sprung im Navigationsverlauf. Die Zeile sucht der Stapel im aktuellen Text wieder. Fehlt die Datei,
/// fällt die Stelle mit Meldung weg. Das Feld „⤒ 2 gemerkt“ im Atlas-Statusfeld steht nur bei nicht leerem
/// Stapel; ein Klick zeigt die Liste (Palette, oberste zuerst), ein Eintrag springt hin und nimmt alles darüber vom
/// Stapel. Der Stapel lebt nur in der Sitzung. Dienste von Base (TAtlasMarksBase) und IDE (IAtlasMarksIde) setzt
/// die Shell beim Start. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.PlaceService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract.Services,
  Atlas.IDE.Bookmarks.Marks.Internals.PlaceStack;

type
  /// <summary>Ortsstapel (#2563): Stellen merken, Rücksprung, Liste und Feld im Statusfeld.</summary>
  TAtlasIdePlaceStack = class(TInterfacedObject, IAtlasPlaceStack)
  public const
    /// <summary>Kennung des Felds im Atlas-Statusfeld.</summary>
    cStatusId = 'placeStack';
  private
    /// <summary>Gemerkte Stellen, die oberste zuletzt.</summary>
    FStack: TArray<TAtlasPlace>;
    /// <summary>Dienste von Base.</summary>
    FBase: TAtlasMarksBase;
    /// <summary>Editor und Palette.</summary>
    FIde: IAtlasMarksIde;
    /// <summary>Text der Taste zum Zurückspringen.</summary>
    FKeyText: TFunc<string>;
    /// <summary>Zwischen Start und Release.</summary>
    FRunning: Boolean;
    /// <summary>Zeigt AText in der Meldungsansicht.</summary>
    procedure Say(const AText: string);
    /// <summary>Aktueller Text von AFileName; '' ohne.</summary>
    function TextOf(const AFileName: string): string;
    /// <summary>Text der Taste zum Zurückspringen; '' ohne.</summary>
    function KeyText: string;
    /// <summary>Feld im Statusfeld nachziehen: „⤒ n gemerkt“, ohne Stellen entfernt.</summary>
    procedure UpdateStatus;
    /// <summary>Zu APlace springen; fehlt die Datei, Meldung und False.</summary>
    function JumpTo(const APlace: TAtlasPlace): Boolean;
    /// <summary>Einträge der Liste, oberste zuerst; Kennung ist der Index im Stapel.</summary>
    function Picks: TArray<TAtlasBookmarkPick>;
    /// <summary>Auswahl der Liste: zur Stelle mit dem Index AId springen und sie vom Stapel nehmen.</summary>
    procedure OpenPick(AId: string);
  public
    /// <inheritdoc/>
    procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AKeyText: TFunc<string>);
    /// <inheritdoc/>
    procedure Release;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    procedure Push;
    /// <inheritdoc/>
    procedure Pop;
    /// <inheritdoc/>
    procedure ShowList;
    /// <summary>Zahl der gemerkten Stellen.</summary>
    function Count: Integer;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Texts,
  Atlas.IDE.Bookmarks.Marks.Internals.Store;

{ TAtlasIdePlaceStack }

procedure TAtlasIdePlaceStack.Say(const AText: string);
begin
  if Assigned(FBase.Message) then
  begin
    FBase.Message(AText);
  end;
end;

function TAtlasIdePlaceStack.TextOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(FBase.CurrentText) then
  begin
    Result := FBase.CurrentText(AFileName);
  end;
end;

/// <summary>Volle Methode an ALine; außerhalb einer Methode der Dateiname.</summary>
function CaptionAt(const AFileName, AText: string; ALine: Integer): string;
var
  mMark: TAtlasBookmark;
begin
  mMark := Default(TAtlasBookmark);
  TAtlasBookmarks.Capture(AText, ALine, mMark);
  Result := mMark.Method;
  if Result = '' then
  begin
    Result := ExtractFileName(AFileName);
  end;
end;

function TAtlasIdePlaceStack.KeyText: string;
begin
  Result := '';
  if Assigned(FKeyText) then
  begin
    Result := FKeyText();
  end;
end;

procedure TAtlasIdePlaceStack.UpdateStatus;
var
  mText: string;
begin
  if not Assigned(FBase.StatusItem) then
  begin
    Exit;
  end;
  mText := '';
  if Length(FStack) > 0 then
  begin
    mText := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackStatus, [Length(FStack)]);
  end;
  FBase.StatusItem(TAtlasStatusExtra.Make(cStatusId, mText,
    TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackHint, [KeyText]),
    procedure(APoint: TPoint)
    begin
      ShowList;
    end));
end;

function TAtlasIdePlaceStack.JumpTo(const APlace: TAtlasPlace): Boolean;
var
  mText: string;
  mLine: Integer;
begin
  mText := TextOf(APlace.FileName);
  Result := (mText <> '') or FileExists(APlace.FileName);
  if not Result then
  begin
    Say(TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackMissing, [ExtractFileName(APlace.FileName)]));
    Exit;
  end;
  mLine := APlace.Line;
  if mText <> '' then
  begin
    mLine := TAtlasPlaceStack.Relocate(APlace, mText);
  end;
  if Assigned(FBase.OpenAt) then
  begin
    FBase.OpenAt(APlace.FileName, mLine, APlace.Column);
  end;
end;

procedure TAtlasIdePlaceStack.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AKeyText: TFunc<string>);
begin
  FBase := ABase;
  FIde := AIde;
  FKeyText := AKeyText;
  FStack := nil;
  FRunning := True;
end;

procedure TAtlasIdePlaceStack.Release;
begin
  FStack := nil;
  if FRunning then
  begin
    UpdateStatus;
  end;
  FRunning := False;
  FBase := Default(TAtlasMarksBase);
  FIde := nil;
  FKeyText := nil;
end;

function TAtlasIdePlaceStack.Running: Boolean;
begin
  Result := FRunning;
end;

function TAtlasIdePlaceStack.Count: Integer;
begin
  Result := Length(FStack);
end;

procedure TAtlasIdePlaceStack.Push;
var
  mFileName, mText: string;
  mLine: Integer;
begin
  if not FRunning or (FIde = nil) then
  begin
    Exit;
  end;
  if not FIde.ActiveFile(mFileName, mLine) or (mFileName = '') then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackNoEditor));
    Exit;
  end;
  mText := TextOf(mFileName);
  TAtlasPlaceStack.Push(FStack, TAtlasPlaceStack.Capture(mFileName, mText, mLine, FIde.ActiveColumn,
    CaptionAt(mFileName, mText, mLine)));
  UpdateStatus;
end;

procedure TAtlasIdePlaceStack.Pop;
var
  mPlace: TAtlasPlace;
begin
  if not FRunning then
  begin
    Exit;
  end;
  // Fehlende Dateien fallen weg; weiter zur nächsten Stelle darunter.
  repeat
    if not TAtlasPlaceStack.Pop(FStack, mPlace) then
    begin
      Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty));
      Break;
    end;
  until JumpTo(mPlace);
  UpdateStatus;
end;

function TAtlasIdePlaceStack.Picks: TArray<TAtlasBookmarkPick>;
var
  mIndex: Integer;
  mPick: TAtlasBookmarkPick;
begin
  Result := nil;
  for mIndex := High(FStack) downto 0 do
  begin
    mPick := Default(TAtlasBookmarkPick);
    mPick.Id := IntToStr(mIndex);
    mPick.Caption := IntToStr(mIndex + 1) + ' · ' + FStack[mIndex].Caption;
    mPick.Path := ExtractFileName(FStack[mIndex].FileName) + ':' + IntToStr(FStack[mIndex].Line + 1);
    Result := Result + [mPick];
  end;
end;

procedure TAtlasIdePlaceStack.OpenPick(AId: string);
var
  mPlace: TAtlasPlace;
begin
  if TAtlasPlaceStack.TakeAt(FStack, StrToIntDef(AId, -1), mPlace) then
  begin
    JumpTo(mPlace);
  end;
  UpdateStatus;
end;

procedure TAtlasIdePlaceStack.ShowList;
begin
  if not FRunning or (FIde = nil) then
  begin
    Exit;
  end;
  if Length(FStack) = 0 then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty));
    Exit;
  end;
  FIde.ShowPalette(Picks, OpenPick);
end;

end.
