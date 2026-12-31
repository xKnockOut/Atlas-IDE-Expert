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
unit Atlas.IDE.Bookmarks.Marks.PlaceService;

interface

uses
  System.SysUtils,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasIdePlaceStack = class
  public const
    /// <summary>Kennung des Felds im Atlas-Statusfeld.</summary>
    cStatusId = 'placeStack';
  public
    /// <summary>Startet den Stapel mit den Diensten ABase und AIde; AKeyText liefert den Text der Taste für
    /// Hinweise.</summary>
    class procedure Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde; const AKeyText: TFunc<string>);
      static;
    /// <summary>Abmelden: Stapel leeren, Feld entfernen, Dienste vergessen (Regel 3).</summary>
    class procedure Release; static;
    /// <summary>True zwischen Start und Stop.</summary>
    class function Running: Boolean; static;
    /// <summary>Stelle der Schreibmarke merken.</summary>
    class procedure Push; static;
    /// <summary>Zur obersten gemerkten Stelle springen und sie vom Stapel nehmen.</summary>
    class procedure Pop; static;
    /// <summary>Liste der gemerkten Stellen zeigen.</summary>
    class procedure ShowList; static;
    /// <summary>Zahl der gemerkten Stellen.</summary>
    class function Count: Integer; static;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Bookmarks.Marks.Texts,
  Atlas.IDE.Bookmarks.Marks.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.PlaceStack;

var
  GStack: TArray<TAtlasPlace>;
  GBase: TAtlasMarksBase;
  GIde: IAtlasMarksIde;
  GKeyText: TFunc<string>;
  GRunning: Boolean;

procedure Say(const AText: string);
begin
  if Assigned(GBase.Message) then
  begin
    GBase.Message(AText);
  end;
end;

function TextOf(const AFileName: string): string;
begin
  Result := '';
  if Assigned(GBase.CurrentText) then
  begin
    Result := GBase.CurrentText(AFileName);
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

function KeyText: string;
begin
  Result := '';
  if Assigned(GKeyText) then
  begin
    Result := GKeyText();
  end;
end;

/// <summary>Feld im Statusfeld nachziehen: „⤒ n gemerkt“, ohne Stellen entfernt.</summary>
procedure UpdateStatus;
var
  mText: string;
begin
  if not Assigned(GBase.StatusItem) then
  begin
    Exit;
  end;
  mText := '';
  if Length(GStack) > 0 then
  begin
    mText := TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackStatus, [Length(GStack)]);
  end;
  GBase.StatusItem(TAtlasStatusExtra.Make(TAtlasIdePlaceStack.cStatusId, mText,
    TAtlasMarksTexts.Fmt(TAtlasMarksTextId.PlaceStackHint, [KeyText]),
    procedure(APoint: TPoint)
    begin
      TAtlasIdePlaceStack.ShowList;
    end));
end;

/// <summary>Zu APlace springen; fehlt die Datei, Meldung und False.</summary>
function JumpTo(const APlace: TAtlasPlace): Boolean;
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
  if Assigned(GBase.OpenAt) then
  begin
    GBase.OpenAt(APlace.FileName, mLine, APlace.Column);
  end;
end;

{ TAtlasIdePlaceStack }

class procedure TAtlasIdePlaceStack.Start(const ABase: TAtlasMarksBase; const AIde: IAtlasMarksIde;
  const AKeyText: TFunc<string>);
begin
  GBase := ABase;
  GIde := AIde;
  GKeyText := AKeyText;
  GStack := nil;
  GRunning := True;
end;

class procedure TAtlasIdePlaceStack.Release;
begin
  GStack := nil;
  if GRunning then
  begin
    UpdateStatus;
  end;
  GRunning := False;
  GBase := Default(TAtlasMarksBase);
  GIde := nil;
  GKeyText := nil;
end;

class function TAtlasIdePlaceStack.Running: Boolean;
begin
  Result := GRunning;
end;

class function TAtlasIdePlaceStack.Count: Integer;
begin
  Result := Length(GStack);
end;

class procedure TAtlasIdePlaceStack.Push;
var
  mFileName, mText: string;
  mLine: Integer;
begin
  if not GRunning or (GIde = nil) then
  begin
    Exit;
  end;
  if not GIde.ActiveFile(mFileName, mLine) or (mFileName = '') then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackNoEditor));
    Exit;
  end;
  mText := TextOf(mFileName);
  TAtlasPlaceStack.Push(GStack, TAtlasPlaceStack.Capture(mFileName, mText, mLine, GIde.ActiveColumn,
    CaptionAt(mFileName, mText, mLine)));
  UpdateStatus;
end;

class procedure TAtlasIdePlaceStack.Pop;
var
  mPlace: TAtlasPlace;
begin
  if not GRunning then
  begin
    Exit;
  end;
  // Fehlende Dateien fallen weg; weiter zur nächsten Stelle darunter.
  repeat
    if not TAtlasPlaceStack.Pop(GStack, mPlace) then
    begin
      Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty));
      Break;
    end;
  until JumpTo(mPlace);
  UpdateStatus;
end;

/// <summary>Einträge der Liste, oberste zuerst; Kennung ist der Index im Stapel.</summary>
function Picks: TArray<TAtlasBookmarkPick>;
var
  mIndex: Integer;
  mPick: TAtlasBookmarkPick;
begin
  Result := nil;
  for mIndex := High(GStack) downto 0 do
  begin
    mPick := Default(TAtlasBookmarkPick);
    mPick.Id := IntToStr(mIndex);
    mPick.Caption := IntToStr(mIndex + 1) + ' · ' + GStack[mIndex].Caption;
    mPick.Path := ExtractFileName(GStack[mIndex].FileName) + ':' + IntToStr(GStack[mIndex].Line + 1);
    Result := Result + [mPick];
  end;
end;

procedure OpenPick(AId: string);
var
  mPlace: TAtlasPlace;
begin
  if TAtlasPlaceStack.TakeAt(GStack, StrToIntDef(AId, -1), mPlace) then
  begin
    JumpTo(mPlace);
  end;
  UpdateStatus;
end;

class procedure TAtlasIdePlaceStack.ShowList;
begin
  if not GRunning or (GIde = nil) then
  begin
    Exit;
  end;
  if Length(GStack) = 0 then
  begin
    Say(TAtlasMarksTexts.Text(TAtlasMarksTextId.PlaceStackEmpty));
    Exit;
  end;
  GIde.ShowPalette(Picks, OpenPick);
end;

end.
