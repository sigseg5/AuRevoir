//
//  Database.h
//  auRevoir
//
//  Created by Patrick Wardle on 5/10/18.
//  Copyright © 2018 Objective-See. All rights reserved.
//

#import <sqlite3.h>
#import <Foundation/Foundation.h>

typedef NS_ENUM(NSUInteger, MessengerTarget)
{
    MessengerTargetSignal = 0,
    MessengerTargetTelegram,
};

@interface Database : NSObject

@property sqlite3 *database;

/* METHODS */

//display name for a supported messenger
+(NSString*)displayNameForMessenger:(MessengerTarget)messenger;

//open db
-(BOOL)open;

//close db
-(void)close;

//get all notifications for the selected messenger
-(NSMutableArray*)getMessages:(BOOL)all messenger:(MessengerTarget)messenger;

//remove all notifications for the selected messenger
-(NSUInteger)removeMessages:(BOOL)all messenger:(MessengerTarget)messenger;

//dump all notification records
-(NSMutableArray*)dumpRecords;

@end
