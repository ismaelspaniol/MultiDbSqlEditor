unit Presentation.ExplorerTreeIcons;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Controls, ImgList,
  Domain.DatabaseTypes;

const
  IMG_FOLDER_CLOSED = 0;
  IMG_FOLDER_OPEN   = 1;
  IMG_DB_IDLE       = 2;
  IMG_DB_ACTIVE     = 3;
  IMG_CAT_TABLES    = 4;
  IMG_CAT_VIEWS     = 5;
  IMG_CAT_PROCS     = 6;
  IMG_CAT_TRIGGERS  = 7;
  IMG_CAT_GENS      = 8;
  IMG_CAT_EXCS      = 9;

  STATE_UNCHECKED   = 0;
  STATE_CHECKED     = 1;

function CreateExplorerTreeImageList(AOwner: TComponent): TImageList;
function CreateExplorerStateImageList(AOwner: TComponent): TImageList;
function ExplorerCategoryImageIndex(const ACat: TSchemaObjectKind): Integer;

implementation

function ExplorerCategoryImageIndex(const ACat: TSchemaObjectKind): Integer;
begin
  case ACat of
    sokTables:     Result := IMG_CAT_TABLES;
    sokViews:      Result := IMG_CAT_VIEWS;
    sokProcedures: Result := IMG_CAT_PROCS;
    sokTriggers:   Result := IMG_CAT_TRIGGERS;
    sokGenerators: Result := IMG_CAT_GENS;
    sokExceptions: Result := IMG_CAT_EXCS;
  else
    Result := IMG_CAT_TABLES;
  end;
end;

procedure BeginIcon(const Bmp: TBitmap);
begin
  Bmp.SetSize(16, 16);
  Bmp.PixelFormat := pf24bit;
  Bmp.Canvas.Brush.Style := bsSolid;
  Bmp.Canvas.Brush.Color := clFuchsia;
  Bmp.Canvas.FillRect(0, 0, 16, 16);
end;

procedure DrawFolderIcon(const Bmp: TBitmap; const AOpen: Boolean);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    { Aba superior }
    Pen.Color := RGBToColor(180, 130, 20);
    Brush.Color := RGBToColor(246, 206, 86);
    Polygon([Point(1, 3), Point(6, 3), Point(8, 5), Point(14, 5), Point(14, 13), Point(1, 13)]);
    if AOpen then
    begin
      Brush.Color := RGBToColor(255, 228, 128);
      Polygon([Point(1, 13), Point(3, 7), Point(15, 7), Point(13, 13)]);
    end
    else
    begin
      Pen.Color := RGBToColor(255, 238, 160);
      MoveTo(2, 6);
      LineTo(13, 6);
    end;
  end;
end;

procedure DrawDatabaseIcon(const Bmp: TBitmap; const AActive: Boolean);
var
  BodyCol, TopCol, EdgeCol, ShineCol: TColor;
begin
  BeginIcon(Bmp);
  if AActive then
  begin
    EdgeCol := RGBToColor(28, 120, 48);
    BodyCol := RGBToColor(94, 196, 84);
    TopCol := RGBToColor(156, 232, 132);
    ShineCol := RGBToColor(214, 250, 198);
  end
  else
  begin
    EdgeCol := RGBToColor(115, 120, 128);
    BodyCol := RGBToColor(178, 184, 192);
    TopCol := RGBToColor(214, 218, 224);
    ShineCol := RGBToColor(238, 240, 244);
  end;

  with Bmp.Canvas do
  begin
    Pen.Color := EdgeCol;
    Brush.Color := BodyCol;
    Rectangle(3, 4, 14, 13);
    Ellipse(3, 10, 14, 15);
    Brush.Color := BodyCol;
    Pen.Color := BodyCol;
    Rectangle(4, 5, 13, 12);

    Pen.Color := EdgeCol;
    MoveTo(3, 4);
    LineTo(3, 12);
    MoveTo(13, 4);
    LineTo(13, 12);

    Brush.Color := TopCol;
    Ellipse(3, 2, 14, 7);

    Pen.Color := ShineCol;
    MoveTo(5, 8);
    LineTo(5, 12);
  end;
end;

procedure DrawTableIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    Pen.Color := RGBToColor(58, 98, 148);
    Brush.Color := clWhite;
    Rectangle(2, 2, 15, 14);

    Brush.Color := RGBToColor(78, 132, 196);
    FillRect(3, 3, 14, 6);

    Pen.Color := RGBToColor(176, 194, 216);
    MoveTo(3, 8);
    LineTo(14, 8);
    MoveTo(3, 11);
    LineTo(14, 11);
    MoveTo(6, 6);
    LineTo(6, 13);
    MoveTo(10, 6);
    LineTo(10, 13);
  end;
end;

procedure DrawViewsIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    Pen.Color := RGBToColor(46, 126, 72);
    MoveTo(8, 5);
    LineTo(8, 8);
    MoveTo(4, 8);
    LineTo(12, 8);
    MoveTo(4, 8);
    LineTo(4, 11);
    MoveTo(12, 8);
    LineTo(12, 11);

    Brush.Color := RGBToColor(110, 210, 120);
    Rectangle(5, 2, 12, 6);
    Rectangle(2, 10, 7, 14);
    Rectangle(9, 10, 15, 14);
  end;
end;

procedure DrawProcedureIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    { Engrenagem azul/verde estilo IBExpert }
    Pen.Color := RGBToColor(32, 108, 142);
    Brush.Color := RGBToColor(78, 178, 214);
    { Dentes }
    FillRect(7, 1, 10, 15);
    FillRect(1, 7, 15, 10);
    Ellipse(3, 3, 14, 14);
    { Miolo }
    Pen.Color := RGBToColor(32, 108, 142);
    Brush.Color := clFuchsia;
    Ellipse(6, 6, 11, 11);
  end;
end;

procedure DrawTriggerIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    Pen.Color := RGBToColor(148, 102, 20);
    Brush.Color := RGBToColor(248, 198, 56);
    Polygon([
      Point(9, 1),
      Point(4, 8),
      Point(8, 8),
      Point(6, 15),
      Point(12, 7),
      Point(8, 7)
    ]);
  end;
end;

procedure DrawGeneratorIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    Pen.Color := RGBToColor(86, 74, 162);
    Brush.Color := RGBToColor(232, 228, 255);
    Rectangle(2, 3, 15, 14);
    { Barras representando sequência 1-2-3 }
    Pen.Color := RGBToColor(86, 74, 162);
    MoveTo(5, 6);
    LineTo(5, 12);
    MoveTo(8, 6);
    LineTo(10, 6);
    MoveTo(10, 6);
    LineTo(8, 9);
    MoveTo(8, 9);
    LineTo(10, 11);
    MoveTo(12, 6);
    LineTo(12, 11);
  end;
end;

procedure DrawExceptionIcon(const Bmp: TBitmap);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    Pen.Color := RGBToColor(172, 38, 38);
    Brush.Color := RGBToColor(246, 110, 96);
    Polygon([Point(8, 2), Point(15, 14), Point(1, 14)]);
    Pen.Color := clWhite;
    MoveTo(8, 6);
    LineTo(8, 10);
    Pixels[8, 12] := clWhite;
  end;
end;

function CreateExplorerTreeImageList(AOwner: TComponent): TImageList;
var
  Bmp: TBitmap;
begin
  Result := TImageList.Create(AOwner);
  Result.Width := 16;
  Result.Height := 16;

  Bmp := TBitmap.Create;
  try
    DrawFolderIcon(Bmp, False);
    Result.AddMasked(Bmp, clFuchsia);

    DrawFolderIcon(Bmp, True);
    Result.AddMasked(Bmp, clFuchsia);

    DrawDatabaseIcon(Bmp, False);
    Result.AddMasked(Bmp, clFuchsia);

    DrawDatabaseIcon(Bmp, True);
    Result.AddMasked(Bmp, clFuchsia);

    DrawTableIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);

    DrawViewsIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);

    DrawProcedureIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);

    DrawTriggerIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);

    DrawGeneratorIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);

    DrawExceptionIcon(Bmp);
    Result.AddMasked(Bmp, clFuchsia);
  finally
    Bmp.Free;
  end;
end;

procedure DrawCheckboxIcon(const Bmp: TBitmap; const AChecked: Boolean);
begin
  BeginIcon(Bmp);
  with Bmp.Canvas do
  begin
    if AChecked then
    begin
      Pen.Color := RGBToColor(21, 128, 61);
      Brush.Color := RGBToColor(22, 163, 74);
      RoundRect(2, 2, 14, 14, 3, 3);
      Pen.Color := clWhite;
      MoveTo(4, 8);
      LineTo(7, 11);
      LineTo(12, 5);
      MoveTo(4, 7);
      LineTo(7, 10);
      LineTo(12, 4);
    end
    else
    begin
      Pen.Color := RGBToColor(148, 163, 184);
      Brush.Color := clWhite;
      RoundRect(2, 2, 14, 14, 3, 3);
    end;
  end;
end;

function CreateExplorerStateImageList(AOwner: TComponent): TImageList;
var
  Bmp: TBitmap;
begin
  Result := TImageList.Create(AOwner);
  Result.Width := 16;
  Result.Height := 16;

  Bmp := TBitmap.Create;
  try
    DrawCheckboxIcon(Bmp, False);
    Result.AddMasked(Bmp, clFuchsia);

    DrawCheckboxIcon(Bmp, True);
    Result.AddMasked(Bmp, clFuchsia);
  finally
    Bmp.Free;
  end;
end;

end.
