
import { before, after, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

import {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} from '@firebase/rules-unit-testing';

import {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  writeBatch,
  Timestamp,
} from 'firebase/firestore';

const projectId = 'demo-clap24-rules';

const rules = readFileSync(
  fileURLToPath(new URL('../../firestore.rules', import.meta.url)),
  'utf8',
);

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules,
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();

    await db.doc('publicProfiles/creator1').set({
      uid: 'creator1',
      fullName: 'Test Creator',
      visibility: 'public',
    });

    await db.doc('publicProfiles/private1').set({
      uid: 'private1',
      fullName: 'Private User',
      visibility: 'private',
    });

    await db.doc('opportunities/opportunity1').set({
      id: 'opportunity1',
      createdBy: 'creator1',
      title: 'Test Opportunity',
      status: 'open',
    });

    await db.doc('conversations/conversation1').set({
      id: 'conversation1',
      participants: ['user1', 'user2'],
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: null,
      unreadCounts: {
        user1: 0,
        user2: 0,
      },
      createdAt: Timestamp.now(),
    });

    await db.doc('posts/post1').set({
      id: 'post1',
      createdBy: 'creator1',
      content: 'Test post',
      likeCount: 0,
      commentCount: 0,
    });

    await db.doc('projects/project1').set({
      id: 'project1',
      ownerId: 'creator1',
      title: 'Test Project',
      description: 'Test description',
    });
  });
});

after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

// --------------------------------------------------
// HELPERS
// --------------------------------------------------

async function seedApplication(applicationId = 'application1') {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore()
      .doc(`applications/${applicationId}`)
      .set({
        id: applicationId,
        opportunityId: 'opportunity1',
        applicantId: 'applicant1',
        creatorId: 'creator1',
        applicantName: 'Test Applicant',
        applicantProfileImage: '',
        message: 'Test application',
        portfolioUrl: '',
        status: 'pending',
        appliedAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      });
  });
}

function validMessage(messageId, overrides = {}) {
  return {
    id: messageId,
    conversationId: 'conversation1',
    senderId: 'user1',
    receiverId: 'user2',
    message: 'Hello!',
    messageType: 'text',
    mediaUrl: null,
    sentAt: Timestamp.now(),
    isRead: false,
    ...overrides,
  };
}

// --------------------------------------------------
// PROFILE TESTS
// --------------------------------------------------

test('A user can read their own private profile', async () => {
  const db = testEnv.authenticatedContext('private1').firestore();

  await assertSucceeds(
    getDoc(doc(db, 'publicProfiles/private1')),
  );
});

test('A signed-in user can read a public profile', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertSucceeds(
    getDoc(doc(db, 'publicProfiles/creator1')),
  );
});

test('A user cannot read another users private profile', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    getDoc(doc(db, 'publicProfiles/private1')),
  );
});

// --------------------------------------------------
// APPLICATION TESTS
// --------------------------------------------------

test('An applicant can apply to an open opportunity', async () => {
  const db = testEnv.authenticatedContext('applicant1').firestore();

  const application = {
    id: 'application1',
    opportunityId: 'opportunity1',
    applicantId: 'applicant1',
    creatorId: 'creator1',
    applicantName: 'Test Applicant',
    applicantProfileImage: '',
    message: 'I would like to apply.',
    portfolioUrl: '',
    status: 'pending',
    appliedAt: Timestamp.now(),
    updatedAt: Timestamp.now(),
  };

  await assertSucceeds(
    setDoc(doc(db, 'applications/application1'), application),
  );
});

test('An applicant cannot fake the opportunity creator ID', async () => {
  const db = testEnv.authenticatedContext('applicant1').firestore();

  const application = {
    id: 'application2',
    opportunityId: 'opportunity1',
    applicantId: 'applicant1',
    creatorId: 'fakeCreator',
    applicantName: 'Test Applicant',
    applicantProfileImage: '',
    message: 'Test application',
    portfolioUrl: '',
    status: 'pending',
    appliedAt: Timestamp.now(),
    updatedAt: Timestamp.now(),
  };

  await assertFails(
    setDoc(doc(db, 'applications/application2'), application),
  );
});

test('The opportunity creator can update an application status', async () => {
  await seedApplication('application3');

  const db = testEnv.authenticatedContext('creator1').firestore();

  await assertSucceeds(
    updateDoc(doc(db, 'applications/application3'), {
      status: 'shortlisted',
      updatedAt: Timestamp.now(),
    }),
  );
});

test('An unrelated user cannot update an application', async () => {
  await seedApplication('application4');

  const db = testEnv.authenticatedContext('stranger').firestore();

  await assertFails(
    updateDoc(doc(db, 'applications/application4'), {
      status: 'accepted',
      updatedAt: Timestamp.now(),
    }),
  );
});

test('An applicant can withdraw their own application', async () => {
  await seedApplication('application5');

  const db = testEnv.authenticatedContext('applicant1').firestore();

  await assertSucceeds(
    updateDoc(doc(db, 'applications/application5'), {
      status: 'withdrawn',
      updatedAt: Timestamp.now(),
    }),
  );
});

test('An applicant cannot accept their own application', async () => {
  await seedApplication('application6');

  const db = testEnv.authenticatedContext('applicant1').firestore();

  await assertFails(
    updateDoc(doc(db, 'applications/application6'), {
      status: 'accepted',
      updatedAt: Timestamp.now(),
    }),
  );
});

test('An applicant cannot change their application ownership', async () => {
  await seedApplication('application7');

  const db = testEnv.authenticatedContext('applicant1').firestore();

  await assertFails(
    updateDoc(doc(db, 'applications/application7'), {
      applicantId: 'anotherUser',
    }),
  );
});

// --------------------------------------------------
// OPPORTUNITY TESTS
// --------------------------------------------------

test('An authenticated user can create their own opportunity', async () => {
  const db = testEnv.authenticatedContext('creator2').firestore();

  await assertSucceeds(
    setDoc(doc(db, 'opportunities/opportunity2'), {
      id: 'opportunity2',
      createdBy: 'creator2',
      title: 'New Opportunity',
      status: 'open',
    }),
  );
});

test('A user cannot create an opportunity using another users ID', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(doc(db, 'opportunities/opportunity2'), {
      id: 'opportunity2',
      createdBy: 'creator1',
      title: 'Fake Opportunity',
      status: 'open',
    }),
  );
});

test('An opportunity owner can close their opportunity', async () => {
  const db = testEnv.authenticatedContext('creator1').firestore();

  await assertSucceeds(
    updateDoc(doc(db, 'opportunities/opportunity1'), {
      status: 'closed',
      updatedAt: Timestamp.now(),
    }),
  );
});

test('An unrelated user cannot edit an opportunity', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'opportunities/opportunity1'), {
      title: 'Unauthorized title',
    }),
  );
});

test('An opportunity owner cannot transfer ownership', async () => {
  const db = testEnv.authenticatedContext('creator1').firestore();

  await assertFails(
    updateDoc(doc(db, 'opportunities/opportunity1'), {
      createdBy: 'user1',
    }),
  );
});

// --------------------------------------------------
// POST TESTS
// --------------------------------------------------

test('A user cannot directly create a post like', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(doc(db, 'posts/post1/likes/user1'), {
      userId: 'user1',
    }),
  );
});

test('A user cannot directly create a post comment', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(doc(db, 'posts/post1/comments/comment1'), {
      userId: 'user1',
      comment: 'Test comment',
    }),
  );
});

// --------------------------------------------------
// PROJECT TESTS
// --------------------------------------------------

test('A project owner can update their project', async () => {
  const db = testEnv.authenticatedContext('creator1').firestore();

  await assertSucceeds(
    updateDoc(doc(db, 'projects/project1'), {
      title: 'Updated Project',
    }),
  );
});

test('Another user cannot update someone elses project', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'projects/project1'), {
      title: 'Unauthorized Update',
    }),
  );
});

test('A project owner cannot transfer project ownership', async () => {
  const db = testEnv.authenticatedContext('creator1').firestore();

  await assertFails(
    updateDoc(doc(db, 'projects/project1'), {
      ownerId: 'user1',
    }),
  );
});

// --------------------------------------------------
// CONVERSATION TESTS
// --------------------------------------------------

test('A conversation participant can read their conversation', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertSucceeds(
    getDoc(doc(db, 'conversations/conversation1')),
  );
});

test('A non-participant cannot read a conversation', async () => {
  const db = testEnv.authenticatedContext('stranger').firestore();

  await assertFails(
    getDoc(doc(db, 'conversations/conversation1')),
  );
});

test('A user can create a valid conversation', async () => {
  const db = testEnv.authenticatedContext('user3').firestore();

  await assertSucceeds(
    setDoc(doc(db, 'conversations/conversation2'), {
      id: 'conversation2',
      participants: ['user3', 'user4'],
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: null,
      unreadCounts: {
        user3: 0,
        user4: 0,
      },
      createdAt: Timestamp.now(),
    }),
  );
});

test('A user cannot create a conversation without being a participant', async () => {
  const db = testEnv.authenticatedContext('user5').firestore();

  await assertFails(
    setDoc(doc(db, 'conversations/conversation3'), {
      id: 'conversation3',
      participants: ['user3', 'user4'],
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: null,
      unreadCounts: {
        user3: 0,
        user4: 0,
      },
      createdAt: Timestamp.now(),
    }),
  );
});

test('A user cannot create a conversation with duplicate participants', async () => {
  const db = testEnv.authenticatedContext('user3').firestore();

  await assertFails(
    setDoc(doc(db, 'conversations/conversation4'), {
      id: 'conversation4',
      participants: ['user3', 'user3'],
      lastMessage: '',
      lastMessageSenderId: '',
      lastMessageAt: null,
      unreadCounts: {
        user3: 0,
      },
      createdAt: Timestamp.now(),
    }),
  );
});

// --------------------------------------------------
// MESSAGE TESTS
// --------------------------------------------------

test('A participant can send a message and increment receiver unread count', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  const batch = writeBatch(db);

  // Create the message once so both documents use exactly
  // the same message ID, preview text, and timestamp.
  const message = validMessage('message1');

  batch.update(doc(db, 'conversations/conversation1'), {
    lastMessageId: message.id,
    lastMessage: message.message,
    lastMessageSenderId: message.senderId,
    lastMessageAt: message.sentAt,
    'unreadCounts.user2': 1,
  });

  batch.set(
    doc(db, 'conversations/conversation1/messages/message1'),
    message,
  );

  await assertSucceeds(batch.commit());
});

test('A non-participant cannot send a message', async () => {
  const db = testEnv.authenticatedContext('stranger').firestore();

  await assertFails(
    setDoc(
      doc(db, 'conversations/conversation1/messages/message2'),
      validMessage('message2', {
        senderId: 'stranger',
      }),
    ),
  );
});

test('A participant cannot send a message as another user', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(
      doc(db, 'conversations/conversation1/messages/message3'),
      validMessage('message3', {
        senderId: 'user2',
      }),
    ),
  );
});

test('A participant cannot send a message to an unrelated receiver', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(
      doc(db, 'conversations/conversation1/messages/message4'),
      validMessage('message4', {
        receiverId: 'stranger',
      }),
    ),
  );
});

test('An empty text message is rejected', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(
      doc(db, 'conversations/conversation1/messages/message5'),
      validMessage('message5', {
        message: '',
      }),
    ),
  );
});

test('An image message without a media URL is rejected', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    setDoc(
      doc(db, 'conversations/conversation1/messages/message6'),
      validMessage('message6', {
        messageType: 'image',
        mediaUrl: '',
      }),
    ),
  );
});

test('The receiver can mark their message as read', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore()
      .doc('conversations/conversation1/messages/message7')
      .set(validMessage('message7'));
  });

  const db = testEnv.authenticatedContext('user2').firestore();

  const batch = writeBatch(db);

  batch.update(
    doc(db, 'conversations/conversation1/messages/message7'),
    {
      isRead: true,
    },
  );

  batch.update(
    doc(db, 'conversations/conversation1'),
    {
      'unreadCounts.user2': 0,
    },
  );

  await assertSucceeds(batch.commit());
});

test('The sender cannot mark their own message as read', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore()
      .doc('conversations/conversation1/messages/message8')
      .set(validMessage('message8'));
  });

  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(
      doc(db, 'conversations/conversation1/messages/message8'),
      {
        isRead: true,
      },
    ),
  );
});

// --------------------------------------------------
// UNREAD COUNT TESTS
// --------------------------------------------------

test('A sender cannot increase their own unread count', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'conversations/conversation1'), {
      lastMessage: 'Hello!',
      lastMessageSenderId: 'user1',
      lastMessageAt: Timestamp.now(),
      'unreadCounts.user1': 1,
      'unreadCounts.user2': 0,
    }),
  );
});

test('A sender cannot increase receiver unread count by more than one', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'conversations/conversation1'), {
      lastMessage: 'Hello!',
      lastMessageSenderId: 'user1',
      lastMessageAt: Timestamp.now(),
      'unreadCounts.user2': 2,
    }),
  );
});

test('A participant cannot change the other users unread count while marking messages read', async () => {
  // Give user2 an existing unread count of 3.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore()
      .doc('conversations/conversation1')
      .update({
        'unreadCounts.user2': 3,
      });
  });

  // user1 must not be allowed to reset user2's unread count.
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'conversations/conversation1'), {
      'unreadCounts.user2': 0,
    }),
  );
});

test('A non-participant cannot change conversation unread counts', async () => {
  const db = testEnv.authenticatedContext('stranger').firestore();

  await assertFails(
    updateDoc(doc(db, 'conversations/conversation1'), {
      'unreadCounts.user2': 0,
    }),
  );
});

test('A participant cannot update conversation preview without creating a message', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();

  await assertFails(
    updateDoc(doc(db, 'conversations/conversation1'), {
      lastMessageId: 'missing-message',
      lastMessage: 'Fake message',
      lastMessageSenderId: 'user1',
      lastMessageAt: Timestamp.now(),
      'unreadCounts.user2': 1,
    }),
  );
});
