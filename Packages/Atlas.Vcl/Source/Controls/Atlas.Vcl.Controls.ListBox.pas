/// <summary>TListBox für Atlas-Fenster, die beim Wechsel des Fokus unter dem Thema der IDE nicht flackert.</summary>
/// <remarks>
/// Liste (TListBox) für Atlas-Fenster, die beim Neuzeichnen nicht flackert.
/// Unter dem Thema der IDE hängt an jeder TListBox ein Stil. Der zeichnet die
/// ganze Liste neu, sobald sie den Fokus bekommt oder verliert (Klick in die
/// Liste, Sprung in den Editor nach der Auswahl), und füllt dabei zuerst die
/// ganze Fläche in der Grundfarbe; danach kommen die Zeilen: Die Liste blitzt
/// kurz leer auf.
/// TAtlasListBox beantwortet WM_ERASEBKGND selbst, bevor der Stil es sieht
/// (WndProc), und füllt nur die Fläche, auf die keine Zeile kommt: unter der
/// letzten Zeile, ohne Zeilen die ganze Liste. Die Zeilen malen ihr Rechteck
/// selbst ganz aus. So wird nichts doppelt gemalt, mit oder ohne Puffer, und
/// die Liste hängt nicht davon ab, ob und wie die VCL in einen Puffer löscht.
/// Gefüllt wird mit dem Pinsel, mit dem die Liste ihre Zeilen malt: Windows
/// fragt ihn per CN_CTLCOLORLISTBOX ab, unter dem Thema der IDE antwortet der
/// Stil (scListBox), ohne Stil die Liste mit Color. Der eigene Pinsel (Color)
/// war unter dem dunklen Thema die Systemfarbe des Fensters, also weiß. Nur
/// eine Liste ohne seClient in StyleElements (ihr Besitzer malt die Fläche
/// selbst in Color) behält den eigenen Pinsel.</remarks>
unit Atlas.Vcl.Controls.ListBox;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls;

type
  TAtlasListBox = class(TListBox)
  private
    FWantReturn: Boolean;
    /// <summary>Füllt auf ADC nur die Fläche unter der letzten Zeile (FreeArea) mit dem Pinsel der Zeilen; die Zeilen
    /// selbst bleiben stehen, daher kein Flackern.</summary>
    procedure EraseOutsideRows(ADC: HDC);
    /// <summary>Pinsel der Zeilen: der des Stils bzw. ohne Stil der Liste; ohne seClient der eigene.</summary>
    function RowBrush(ADC: HDC): HBRUSH;
  protected
    /// <summary>WM_ERASEBKGND selbst beantworten: nur die Fläche ohne Zeilen füllen. Mit WantReturn auch Enter
    /// beanspruchen.</summary>
    procedure WndProc(var Message: TMessage); override;
  public
    /// <summary>Fläche, auf die keine Zeile kommt (unter der letzten Zeile); leer, wenn die Zeilen die Liste
    /// füllen.</summary>
    function FreeArea: TRect;
    /// <summary>Breite und Höhe eines Zeichens in der Schrift der Liste, für Listen in fester Schrift. Gemessen am
    /// Bildschirm, nicht am eigenen Fenster: Vor dessen Anlegen fehlt es.</summary>
    function FontCell: TSize;
    /// <summary>True: Enter kommt in der Liste an (OnKeyDown), statt den Default-Knopf des Formulars zu klicken.
    /// </summary>
    property WantReturn: Boolean read FWantReturn write FWantReturn;
  end;

implementation

uses
  Vcl.Graphics;

{ TAtlasListBox }

function TAtlasListBox.FontCell: TSize;
var
  mDC: HDC;
  mCanvas: TCanvas;
begin
  mDC := GetDC(0);
  mCanvas := TCanvas.Create;
  try
    mCanvas.Handle := mDC;
    mCanvas.Font := Font;
    Result := mCanvas.TextExtent('0');
  finally
    mCanvas.Handle := 0;
    mCanvas.Free;
    ReleaseDC(0, mDC);
  end;
end;

function TAtlasListBox.FreeArea: TRect;
var
  mBottom: Integer;
begin
  Result := ClientRect;
  if Count = 0 then
  begin
    Exit;
  end;
  // ItemRect kennt auch Zeilen unterhalb des sichtbaren Bereichs; dann ist nichts frei.
  mBottom := ItemRect(Count - 1).Bottom;
  if mBottom >= Result.Bottom then
  begin
    Result := TRect.Empty;
    Exit;
  end;
  if mBottom > Result.Top then
  begin
    Result.Top := mBottom;
  end;
end;

function TAtlasListBox.RowBrush(ADC: HDC): HBRUSH;
begin
  Result := Brush.Handle;
  if not (seClient in StyleElements) then
  begin
    Exit;
  end;
  // Wie Windows vor dem Malen der Zeilen; ohne Antwort bleibt der eigene Pinsel.
  Result := HBRUSH(Perform(CN_CTLCOLORLISTBOX, WPARAM(ADC), LPARAM(Handle)));
  if Result = 0 then
  begin
    Result := Brush.Handle;
  end;
end;

procedure TAtlasListBox.EraseOutsideRows(ADC: HDC);
var
  mArea: TRect;
begin
  mArea := FreeArea;
  if not mArea.IsEmpty then
  begin
    FillRect(ADC, mArea, RowBrush(ADC));
  end;
end;

procedure TAtlasListBox.WndProc(var Message: TMessage);
begin
  // Vor inherited: Dort sieht der Stil der IDE die Nachricht zuerst und füllte die ganze Fläche.
  if (Message.Msg = WM_ERASEBKGND) and HandleAllocated then
  begin
    EraseOutsideRows(HDC(Message.WParam));
    Message.Result := 1;
    Exit;
  end;
  if FWantReturn and (Message.Msg = CM_WANTSPECIALKEY) and (Message.WParam = VK_RETURN) then
  begin
    Message.Result := 1;
    Exit;
  end;
  inherited WndProc(Message);
end;

end.
